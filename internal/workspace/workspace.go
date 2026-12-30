package workspace

import (
	"os"
	"path/filepath"
)

// Getwd returns the current working directory, resolved with Resolve.
func Getwd() (string, error) {
	cwd, err := os.Getwd()
	if err != nil {
		return "", err
	}
	return Resolve(cwd), nil
}

// Resolve returns path with symlinks resolved, so a workspace reached through
// a symlink is scoped to the same directory as the real path. If the path
// cannot be resolved, it is returned unchanged.
func Resolve(path string) string {
	resolved, err := filepath.EvalSymlinks(path)
	if err != nil {
		return path
	}
	return resolved
}
