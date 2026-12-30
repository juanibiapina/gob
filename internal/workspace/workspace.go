package workspace

import (
	"os"
	"path/filepath"
)

// Getwd returns the current working directory with symlinks resolved, so a
// workspace reached through a symlink is scoped to the same directory as the
// real path. If the path cannot be resolved, the unresolved directory is
// returned.
func Getwd() (string, error) {
	cwd, err := os.Getwd()
	if err != nil {
		return "", err
	}
	resolved, err := filepath.EvalSymlinks(cwd)
	if err != nil {
		return cwd, nil
	}
	return resolved, nil
}
