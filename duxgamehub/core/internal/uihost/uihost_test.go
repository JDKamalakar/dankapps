package uihost

import (
	"testing"

	"github.com/stretchr/testify/assert"
)

func TestChildEnvironDropsWhatWasForTheHost(t *testing.T) {
	env := []string{"HOME=/h", "DGAMEHUB_START_HIDDEN=1", "DGAMEHUB_SELECTED=old"}
	assert.Equal(t, []string{"HOME=/h", "DGAMEHUB_UI_CHILD=1", "DGAMEHUB_SELECTED=new"}, childEnviron(env, "new"))
	assert.Equal(t, "DGAMEHUB_START_HIDDEN=1", env[1])
}
