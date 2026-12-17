// Package qtruntimeembed runs the dgamehub UI on libdux-qt-runtime. Builds with the
// withqtruntime tag (QTRUNTIME=1) carry the library inside the binary.
package qtruntimeembed

import (
	"fmt"
	"os"
	"syscall"

	"github.com/duxlabs-dev/dux-go/qtruntime"
	"github.com/ebitengine/purego"
)

// Extract is the qtruntime.Locator for the embedded copy: "" when this build has none.
var Extract = qtruntime.Embedded(libFS, "lib", "dgamehub")

// MaybeRunAndExit runs the runtime when invoked as `dgamehub qs ...` and exits.
func MaybeRunAndExit() {
	if len(os.Args) > 1 && os.Args[1] == qtruntime.Subcommand {
		requireSystemRuntime()
	}
	qtruntime.MaybeRunAndExit(Extract)
}

// Exec replaces this process with the UI for the QML config in dir.
func Exec(dir string, env []string) error {
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	return syscall.Exec(exe, []string{exe, qtruntime.Subcommand, "-p", dir}, env)
}

// requireSystemRuntime exits with install instructions when no runtime loads.
// A successful dlopen stays open, so qtruntime reuses it.
func requireSystemRuntime() {
	if path, err := qtruntime.Locate(Extract); err != nil || path != qtruntime.Soname {
		return
	}
	var loadErr error
	for _, lib := range []string{qtruntime.Soname, "libdux-qt-base.so.0"} {
		_, err := purego.Dlopen(lib, purego.RTLD_NOW|purego.RTLD_GLOBAL)
		if err == nil {
			return
		}
		if loadErr == nil {
			loadErr = err
		}
	}
	fmt.Fprintf(os.Stderr, "dgamehub: cannot load %s: %v\n", qtruntime.Soname, loadErr)
	fmt.Fprintln(os.Stderr, "Install the dux-qt-runtime package, or rebuild with `make QTRUNTIME=1` to bundle it.")
	os.Exit(127)
}
