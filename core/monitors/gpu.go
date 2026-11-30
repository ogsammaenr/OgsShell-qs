package monitors

import (
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/NVIDIA/go-nvml/pkg/nvml"
)

type GPUInfo struct {
	GPUTemp    float64 `json:"gpu_temp"`
	GPUPercent float64 `json:"gpu_percent"`
}

var (
	gpuInitOnce        sync.Once
	nvidiaDriverExists bool
	nvidiaPowerPath    string
	sysfsBusyPaths     []string
	sysfsTempPaths     []string

	nvmlMu            sync.Mutex
	nvmlActive        bool
	nvmlDevice        nvml.Device
	nvmlIdleTicks     int
	nvmlCooldownUntil time.Time
)

const (
	nvmlIdleShutdownTicks = 6
	nvmlIdleCooldown      = 15 * time.Second
)

func initGPUPaths() {
	gpuInitOnce.Do(func() {
		if _, err := os.Stat("/proc/driver/nvidia/version"); err == nil {
			nvidiaDriverExists = true
		}

		// Locate NVIDIA PCI runtime_status once so we NEVER wake a D3cold-suspended dGPU
		cards, _ := filepath.Glob("/sys/class/drm/card*/device/vendor")
		for _, vf := range cards {
			data, err := os.ReadFile(vf)
			if err != nil {
				continue
			}
			if strings.TrimSpace(string(data)) == "0x10de" {
				p := filepath.Join(filepath.Dir(vf), "power", "runtime_status")
				if _, err := os.Stat(p); err == nil {
					nvidiaPowerPath = p
					break
				}
			}
		}

		sysfsBusyPaths, _ = filepath.Glob("/sys/class/drm/card*/device/gpu_busy_percent")
		sysfsTempPaths, _ = filepath.Glob("/sys/class/drm/card*/device/hwmon/hwmon*/temp1_input")
	})
}

func isNvidiaSuspended() bool {
	if nvidiaPowerPath == "" {
		return false
	}
	data, err := os.ReadFile(nvidiaPowerPath)
	if err != nil {
		return false
	}
	return strings.TrimSpace(string(data)) == "suspended"
}

func ReadGPU() (GPUInfo, error) {
	initGPUPaths()

	if nvidiaDriverExists {
		// Never touch NVML while discrete GPU is sleeping in D3cold (preserves laptop battery & 0% CPU)
		if isNvidiaSuspended() {
			shutdownNVMLIfActive()
			return GPUInfo{
				GPUPercent: 0.0,
				GPUTemp:    -1.0,
			}, nil
		}

		info, err := readNvidiaNVML()
		if err == nil && (info.GPUTemp >= 0 || info.GPUPercent >= 0) {
			return info, nil
		}
	}

	usage, _ := readSysfsGPUUsage()
	temp, _ := readSysfsGPUTemp()

	return GPUInfo{
		GPUPercent: usage,
		GPUTemp:    temp,
	}, nil
}

func readSysfsGPUUsage() (float64, error) {
	for _, match := range sysfsBusyPaths {
		data, err := os.ReadFile(match)
		if err == nil {
			percent, err := strconv.ParseFloat(strings.TrimSpace(string(data)), 64)
			if err == nil && percent >= 0 {
				return percent, nil
			}
		}
	}
	return -1.0, fmt.Errorf("GPU kullanım verisi okunamadı")
}

// readSysfsGPUTemp: AMD/Intel GPU'lar için hwmon üzerindeki temp1_input dosyasını okur.
func readSysfsGPUTemp() (float64, error) {
	for _, match := range sysfsTempPaths {
		data, err := os.ReadFile(match)
		if err == nil {
			rawMilli, err := strconv.ParseFloat(strings.TrimSpace(string(data)), 64)
			if err == nil && rawMilli > 0 {
				return rawMilli / 1000.0, nil
			}
		}
	}
	return -1.0, fmt.Errorf("GPU hwmon sıcaklık sensörü bulunamadı")
}

func shutdownNVMLIfActive() {
	nvmlMu.Lock()
	defer nvmlMu.Unlock()
	if nvmlActive {
		_ = nvml.Shutdown()
		nvmlActive = false
		nvmlIdleTicks = 0
	}
}

// readNvidiaNVML: Keeps a persistent NVML handle while the dGPU is actively used
// (avoiding 1Hz Init/Shutdown CPU & RAM thrashing), and releases it after consecutive
// 0% idle ticks on hybrid systems so Linux PCI runtime PM can suspend the dGPU to D3cold.
func readNvidiaNVML() (GPUInfo, error) {
	nvmlMu.Lock()
	defer nvmlMu.Unlock()

	if !nvmlActive {
		// Respect cooldown window after idle shutdown so Linux PCI runtime PM can suspend the dGPU
		if !nvmlCooldownUntil.IsZero() && time.Now().Before(nvmlCooldownUntil) {
			return GPUInfo{GPUTemp: -1.0, GPUPercent: 0.0}, nil
		}
		if ret := nvml.Init(); ret != nvml.SUCCESS {
			return GPUInfo{GPUTemp: -1.0, GPUPercent: -1.0}, fmt.Errorf("NVML başlatılamadı: %s", nvml.ErrorString(ret))
		}
		dev, ret := nvml.DeviceGetHandleByIndex(0)
		if ret != nvml.SUCCESS {
			_ = nvml.Shutdown()
			return GPUInfo{GPUTemp: -1.0, GPUPercent: -1.0}, fmt.Errorf("GPU 0 alınamadı: %s", nvml.ErrorString(ret))
		}
		nvmlDevice = dev
		nvmlActive = true
		nvmlIdleTicks = 0
	}

	gpuPercent := -1.0
	if utilization, ret := nvmlDevice.GetUtilizationRates(); ret == nvml.SUCCESS {
		gpuPercent = float64(utilization.Gpu)
	} else {
		// Handle stale NVML context cleanly on driver/suspend transition
		_ = nvml.Shutdown()
		nvmlActive = false
		return GPUInfo{GPUTemp: -1.0, GPUPercent: -1.0}, fmt.Errorf("NVML okuma hatası: %s", nvml.ErrorString(ret))
	}

	gpuTemp := -1.0
	if temp, ret := nvmlDevice.GetTemperature(nvml.TEMPERATURE_GPU); ret == nvml.SUCCESS {
		gpuTemp = float64(temp)
	}

	// On hybrid laptops (where nvidiaPowerPath exists), release NVML when dGPU stays at 0%
	// so the kernel can enter D3cold sleep without being held awake by an open /dev/nvidia handle.
	if nvidiaPowerPath != "" {
		if gpuPercent <= 0 {
			nvmlIdleTicks++
			if nvmlIdleTicks >= nvmlIdleShutdownTicks {
				_ = nvml.Shutdown()
				nvmlActive = false
				nvmlIdleTicks = 0
				nvmlCooldownUntil = time.Now().Add(nvmlIdleCooldown)
			}
		} else {
			nvmlIdleTicks = 0
		}
	}

	return GPUInfo{
		GPUTemp:    gpuTemp,
		GPUPercent: gpuPercent,
	}, nil
}
