package server

import (
	"errors"
	"log"
	"net"
	"os"
	"strings"
	"syscall"

	"golang.zx2c4.com/wireguard/conn"
)

// SafeBind wraps a conn.Bind implementation to protect Windows hosts
// from transient WSAECONNRESET (10054) errors resulting from ICMP port unreachable
// messages that would otherwise kill the server's UDP receive routine.
type SafeBind struct {
	delegate conn.Bind
}

// NewSafeBind creates a new SafeBind wrapper
func NewSafeBind(delegate conn.Bind) conn.Bind {
	return &SafeBind{delegate: delegate}
}

// Standard conn.Bind interface implementations:

func (s *SafeBind) Open(port uint16) ([]conn.ReceiveFunc, uint16, error) {
	fns, actualPort, err := s.delegate.Open(port)
	if err != nil {
		return nil, 0, err
	}

	wrappedFns := make([]conn.ReceiveFunc, len(fns))
	for i, fn := range fns {
		wrappedFns[i] = s.wrapReceiveFunc(fn)
	}

	return wrappedFns, actualPort, nil
}

func (s *SafeBind) Close() error {
	return s.delegate.Close()
}

func (s *SafeBind) Send(bufs [][]byte, ep conn.Endpoint) error {
	return s.delegate.Send(bufs, ep)
}

func (s *SafeBind) ParseEndpoint(str string) (conn.Endpoint, error) {
	return s.delegate.ParseEndpoint(str)
}

func (s *SafeBind) SetMark(mark uint32) error {
	return s.delegate.SetMark(mark)
}

func (s *SafeBind) BatchSize() int {
	return s.delegate.BatchSize()
}

// Support for optional BindSocketToInterface on Windows
func (s *SafeBind) BindSocketToInterface4(interfaceIndex uint32, blackhole bool) error {
	if b, ok := s.delegate.(conn.BindSocketToInterface); ok {
		return b.BindSocketToInterface4(interfaceIndex, blackhole)
	}
	return nil
}

func (s *SafeBind) BindSocketToInterface6(interfaceIndex uint32, blackhole bool) error {
	if b, ok := s.delegate.(conn.BindSocketToInterface); ok {
		return b.BindSocketToInterface6(interfaceIndex, blackhole)
	}
	return nil
}

// wrapReceiveFunc wraps the receive function to ignore WSAECONNRESET errors
func (s *SafeBind) wrapReceiveFunc(rx conn.ReceiveFunc) conn.ReceiveFunc {
	return func(bufs [][]byte, sizes []int, eps []conn.Endpoint) (int, error) {
		for {
			n, err := rx(bufs, sizes, eps)
			if err != nil {
				if isConnResetError(err) {
					log.Printf("[SafeBind] Ignoring transient WSAECONNRESET / WSAENETRESET error: %v\n", err)
					continue // Call Read again to keep loop active
				}
				return n, err
			}
			return n, nil
		}
	}
}

// isConnResetError detects Windows connection reset socket errors
func isConnResetError(err error) bool {
	if err == nil {
		return false
	}
	var se *net.OpError
	if errors.As(err, &se) {
		var sc *os.SyscallError
		if errors.As(se.Err, &sc) {
			if errno, ok := sc.Err.(syscall.Errno); ok {
				// WSAECONNRESET = 10054, WSAENETRESET = 10052, syscall.ECONNRESET = 54
				return errno == 10054 || errno == 10052 || errno == syscall.ECONNRESET
			}
		}
	}
	errMsg := err.Error()
	return strings.Contains(errMsg, "forcibly closed") || strings.Contains(errMsg, "connection reset")
}
