package main

import (
	"os"

	"github.com/duxlabs/duxgamehub/core/internal/compat"
	"github.com/duxlabs/duxgamehub/core/internal/qtruntimeembed"
	"github.com/duxlabs/duxgamehub/core/internal/runner"
	"github.com/duxlabs/duxgamehub/core/internal/uihost"
	"github.com/duxlabs-dev/dux-go/log"
	"github.com/duxlabs-dev/dux-go/qtruntime"
)

var (
	Version   = "dev"
	BuildTime = "unknown"
	Commit    = "unknown"
)

func main() {
	runner.MaybeFollowAndExit()
	compat.MaybeCheckVulkanAndExit()
	uihost.MaybeRunAndExit()
	log.SetEnvPrefix(envPrefix)
	qtruntime.MaybeRunAndExit(qtruntimeembed.Extract)
	if err := rootCmd.Execute(); err != nil {
		log.Errorf("%v", err)
		os.Exit(1)
	}
}
