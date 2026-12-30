package daemon

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/juanibiapina/gob/internal/workspace"
)

func TestLoadMovesJobsFromSymlinkToRealPath(t *testing.T) {
	db, err := OpenDatabase(filepath.Join(t.TempDir(), "state.db"))
	if err != nil {
		t.Fatal(err)
	}
	defer db.Close()
	store := NewStore(db)

	dir := workspace.Resolve(t.TempDir())
	real, link := filepath.Join(dir, "real"), filepath.Join(dir, "link")
	if err := os.Mkdir(real, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(real, link); err != nil {
		t.Fatal(err)
	}
	missing := filepath.Join(dir, "missing")

	jm, executor := newEstimateTestManager(t, store)
	add := func(name, workdir string, blocked bool) *Job {
		t.Helper()
		job, _, err := jm.AddJob([]string{name}, workdir, "", false, nil)
		if err != nil {
			t.Fatal(err)
		}
		finishOnItsOwn(t, jm, executor, job.ID)
		if blocked {
			if _, err := db.Exec("UPDATE jobs SET blocked = 1, description = 'careful' WHERE id = ?", job.ID); err != nil {
				t.Fatal(err)
			}
		}
		return job
	}
	moved := add("only-link", link, false)
	duplicate := add("both", link, true)
	kept := add("both", real, false)
	unresolvable := add("gone", missing, false)

	// The second load checks that the changes were persisted.
	var reloaded *JobManager
	for range 2 {
		reloaded = NewJobManagerWithExecutor(t.TempDir(), nil, executor, store)
		if err := reloaded.LoadFromStore(); err != nil {
			t.Fatal(err)
		}
	}

	if got := len(reloaded.ListJobs(real)); got != 2 {
		t.Fatalf("got %d jobs in the real path, want 2", got)
	}
	if job := reloaded.FindJobByCommand([]string{"only-link"}, real); job == nil || job.ID != moved.ID || job.RunCount != 1 {
		t.Fatalf("job stored under the symlink was not moved intact: %+v", job)
	}
	if job := reloaded.FindJobByCommand([]string{"gone"}, missing); job == nil || job.ID != unresolvable.ID {
		t.Fatalf("job in a missing directory changed: %+v", job)
	}

	merged := reloaded.FindJobByCommand([]string{"both"}, real)
	if merged == nil || merged.ID != kept.ID {
		t.Fatalf("got merged job %+v, want ID %s", merged, kept.ID)
	}
	if merged.RunCount != 2 || merged.SuccessCount != 2 || !merged.Blocked || merged.Description != "careful" {
		t.Fatalf("merged job lost data: %+v", merged)
	}
	if runs, err := reloaded.ListRunsForJob(kept.ID); err != nil || len(runs) != 2 {
		t.Fatalf("got %d runs (err %v), want 2", len(runs), err)
	}
	if _, err := reloaded.ListRunsForJob(duplicate.ID); err == nil {
		t.Fatal("duplicate job still exists")
	}
}
