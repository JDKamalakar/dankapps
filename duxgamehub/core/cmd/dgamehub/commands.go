package main

import (
	"fmt"
	"os"
	"path/filepath"

	"github.com/spf13/cobra"
)

func resolveDefaultShellDir() string {
	var candidates []string
	if exe, err := os.Executable(); err == nil {
		d := filepath.Dir(exe)
		candidates = append(candidates,
			filepath.Join(d, "../share/quickshell/duxgamehub"),
			filepath.Join(d, "../quickshell"),
			filepath.Join(d, "quickshell"),
		)
	}
	if home, err := os.UserHomeDir(); err == nil {
		candidates = append(candidates, filepath.Join(home, ".local/share/quickshell/duxgamehub"))
	}
	candidates = append(candidates,
		"/usr/local/share/quickshell/duxgamehub",
		"/usr/share/quickshell/duxgamehub",
		"quickshell",
	)
	for _, c := range candidates {
		if abs, err := filepath.Abs(c); err == nil {
			if _, err := os.Stat(filepath.Join(abs, "shell.qml")); err == nil {
				return abs
			}
		}
	}
	return ""
}

func resolveConfig(cmd *cobra.Command, args []string) error {
	cfgVar := shellApp.CustomConfigVar()
	if *cfgVar == "" && os.Getenv(envPrefix+"_SHELL_DIR") == "" {
		if dir := resolveDefaultShellDir(); dir != "" {
			*cfgVar = dir
		}
	}
	return shellApp.ResolveConfig(cmd, args)
}

var rootCmd = &cobra.Command{
	Use:           appID,
	Short:         "Launcher for Linux native games",
	Long:          "Without arguments " + appID + " shows its window and starts the app first when it is not running.",
	Args:          cobra.NoArgs,
	SilenceErrors: true,
	SilenceUsage:  true,
	PreRunE:       resolveConfig,
	RunE: func(*cobra.Command, []string) error {
		return shellApp.CallOrLaunch("ui.show", nil)
	},
}

var versionCmd = &cobra.Command{
	Use:   "version",
	Short: "Show version information",
	Run: func(*cobra.Command, []string) {
		fmt.Printf("%s %s (commit %s, built %s)\n", appID, Version, Commit, BuildTime)
	},
}

func init() {
	if os.Getenv(envPrefix+"_SHELL_DIR") == "" {
		if dir := resolveDefaultShellDir(); dir != "" {
			_ = os.Setenv(envPrefix+"_SHELL_DIR", dir)
		}
	}
	rootCmd.PersistentFlags().StringVarP(shellApp.CustomConfigVar(), "config", "c", "", "Path to a UI config dir (containing shell.qml) to use instead of the embedded UI (env: "+envPrefix+"_SHELL_DIR)")

	rootCmd.AddCommand(versionCmd)
	rootCmd.AddCommand(ipcCmd)
	rootCmd.AddCommand(playCmd)
	rootCmd.AddCommand(shellApp.Commands()...)
}
