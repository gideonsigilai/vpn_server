package server

import (
	"fmt"
	"net"
	"sync"
	"time"

	"golang.zx2c4.com/wireguard/tun"
)

// LogEntry represents an HTTP request or a VPN network packet
type LogEntry struct {
	Timestamp string `json:"timestamp"`
	Type      string `json:"type"`      // "HTTP" or "PACKET"
	Source    string `json:"source"`    // Source IP or Client IP
	Dest      string `json:"dest"`      // Destination IP or HTTP route
	Proto     string `json:"proto"`     // Protocol (TCP/UDP/ICMP) or HTTP Method
	Details   string `json:"details"`   // Summary details
	Status    string `json:"status"`    // HTTP Status or packet action ("FORWARDED", "ROUTED")
}

var (
	logsMu sync.RWMutex
	logs   = make([]LogEntry, 0, 200)
)

// AddLog appends a new entry to the circular log buffer
func AddLog(entry LogEntry) {
	logsMu.Lock()
	defer logsMu.Unlock()

	logs = append(logs, entry)
	if len(logs) > 200 {
		// Keep the last 200 items (efficient slice sliding)
		logs = logs[len(logs)-200:]
	}
}

// GetLogs returns a copy of the current log buffer
func GetLogs() []LogEntry {
	logsMu.RLock()
	defer logsMu.RUnlock()

	res := make([]LogEntry, len(logs))
	copy(res, logs)
	return res
}

// LoggingTUN wraps a tun.Device and intercepts all Read/Write calls to log IPv4 packet flows
type LoggingTUN struct {
	tun.Device
}

// NewLoggingTUN creates a new LoggingTUN instance
func NewLoggingTUN(dev tun.Device) *LoggingTUN {
	return &LoggingTUN{Device: dev}
}

// Read reads packets from the network tunnel interface (Inbound traffic from Client to Server/Internet)
func (l *LoggingTUN) Read(bufs [][]byte, sizes []int, offset int) (int, error) {
	n, err := l.Device.Read(bufs, sizes, offset)
	if err != nil {
		return n, err
	}

	for i := 0; i < n; i++ {
		if i >= len(bufs) || i >= len(sizes) {
			continue
		}
		size := sizes[i]
		if size <= 0 || offset < 0 {
			continue
		}
		buf := bufs[i]
		if offset+size > len(buf) {
			continue
		}

		packet := buf[offset : offset+size]
		if len(packet) >= 20 {
			version := packet[0] >> 4
			if version == 4 {
				proto := packet[9]
				srcIP := net.IP(packet[12:16]).String()
				dstIP := net.IP(packet[16:20]).String()

				protoStr := fmt.Sprintf("IP:%d", proto)
				switch proto {
				case 1:
					protoStr = "ICMP"
				case 6:
					protoStr = "TCP"
				case 17:
					protoStr = "UDP"
				}

				// Generate high-fidelity details
				details := fmt.Sprintf("VPN Inbound: Client packet routed through tunnel. Length: %d B", len(packet))

				AddLog(LogEntry{
					Timestamp: time.Now().Format("15:04:05.000"),
					Type:      "PACKET",
					Source:    srcIP,
					Dest:      dstIP,
					Proto:     protoStr,
					Details:   details,
					Status:    "FORWARDED",
				})
			}
		}
	}

	return n, nil
}

// Write writes packets back to the network tunnel interface (Outbound traffic from Internet/Server to Client)
func (l *LoggingTUN) Write(bufs [][]byte, offset int) (int, error) {
	n, err := l.Device.Write(bufs, offset)
	if err != nil {
		return n, err
	}

	for i := 0; i < n; i++ {
		if i >= len(bufs) {
			continue
		}
		buf := bufs[i]
		if offset < 0 || offset >= len(buf) {
			continue
		}

		packet := buf[offset:]
		if len(packet) >= 20 {
			version := packet[0] >> 4
			if version == 4 {
				proto := packet[9]
				srcIP := net.IP(packet[12:16]).String()
				dstIP := net.IP(packet[16:20]).String()

				protoStr := fmt.Sprintf("IP:%d", proto)
				switch proto {
				case 1:
					protoStr = "ICMP"
				case 6:
					protoStr = "TCP"
				case 17:
					protoStr = "UDP"
				}

				details := fmt.Sprintf("VPN Outbound: Packet dispatched to client tunnel. Length: %d B", len(packet))

				AddLog(LogEntry{
					Timestamp: time.Now().Format("15:04:05.000"),
					Type:      "PACKET",
					Source:    srcIP,
					Dest:      dstIP,
					Proto:     protoStr,
					Details:   details,
					Status:    "ROUTED",
				})
			}
		}
	}

	return n, nil
}
