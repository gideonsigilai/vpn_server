//go:build windows
// +build windows

package server

import (
	"log"
	"os"
	"path/filepath"
	"golang.org/x/sys/windows"
)

func init() {
	// Set the DLL directory to search in the "server" directory for wintun.dll.
	// We'll check both the current working directory's "server" folder and the executable's "server" folder.
	
	// 1. Try executable's directory / server
	if execPath, err := os.Executable(); err == nil {
		execDir := filepath.Dir(execPath)
		serverPath := filepath.Join(execDir, "server")
		if _, err := os.Stat(filepath.Join(serverPath, "wintun.dll")); err == nil {
			if _, err := windows.LoadLibrary(filepath.Join(serverPath, "wintun.dll")); err == nil {
				log.Printf("[Wintun-Setup] wintun.dll explicitly loaded from executable's relative path: %s", serverPath)
				return
			}
		}
	}

	// 2. Try current working directory / server
	if absPath, err := filepath.Abs("server"); err == nil {
		if _, err := os.Stat(filepath.Join(absPath, "wintun.dll")); err == nil {
			if _, err := windows.LoadLibrary(filepath.Join(absPath, "wintun.dll")); err == nil {
				log.Printf("[Wintun-Setup] wintun.dll explicitly loaded from CWD's relative path: %s", absPath)
				return
			}
		}
	}

	// 3. Fallback: just set it to CWD's "server" folder anyway
	if absPath, err := filepath.Abs("server"); err == nil {
		_ = windows.SetDllDirectory(absPath)
		windows.LoadLibrary(filepath.Join(absPath, "wintun.dll"))
		log.Printf("[Wintun-Setup] DLL search directory set to fallback path: %s", absPath)
	}
}
