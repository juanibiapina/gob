# Daemon Architecture

## Overview

`gob` uses a daemon-based architecture similar to tmux. The daemon runs in the background and manages all job processes, while CLI commands and the TUI act as clients that communicate with the daemon via a Unix socket.

**Platform Support:** Unix-like systems only (Linux, macOS, BSD). Windows is not supported due to reliance on Unix sockets, signals, and process groups.

## Components

### Daemon Process

The daemon is a long-running background process that:

- **Manages all job processes**: Creates, monitors, and terminates jobs
- **Maintains job state**: Persists job metadata to SQLite database
- **Listens on Unix socket**: Accepts connections from multiple clients simultaneously
- **Handles client requests**: Processes commands (add, stop, list, etc.) and sends responses
- **Broadcasts events**: Notifies subscribed clients of job state changes
- **Manages job output**: Writes stdout/stderr to log files
- **Handles crash recovery**: Detects unclean shutdowns and cleans up orphaned processes

The daemon is an internal implementation detail—users interact only with regular commands (`add`, `list`, etc.), which handle daemon lifecycle transparently.

### Client Commands

All commands (`add`, `list`, `stop`, etc.) are clients that:

1. Check if daemon is running (probe the socket)
2. Auto-start daemon if not running
3. Connect to Unix socket
4. Send request and receive response
5. Close connection (or keep open for event subscriptions)

## File Locations

Files are stored in two locations based on their persistence requirements. See [`gob/paths/paths.blood`](../gob/paths/paths.blood) for each system's defaults.

### Runtime Files (`$XDG_RUNTIME_DIR/gob/`)

Ephemeral files that don't need to survive reboots:

| File | Path |
|------|------|
| Unix socket | `daemon.sock` |
| PID file | `daemon.pid` |
| Lock, held while a daemon lives | `daemon.lock` |
| Daemon log | `daemon.log` |
| Startup errors | `daemon.stderr` |

### State Files (`$XDG_STATE_HOME/gob/`)

Persistent files that survive reboots:

| File | Path |
|------|------|
| SQLite database | `state.db` |
| Job stdout | `logs/{job_id}-{run_seq}.stdout.log` |
| Job stderr | `logs/{job_id}-{run_seq}.stderr.log` |

## Communication Protocol

Each message is one line of JSON. See [`gob/core/protocol.blood`](../gob/core/protocol.blood) for requests and responses, and [`gob/core/registry.blood`](../gob/core/registry.blood) for events.

## Multiple Clients

The daemon handles multiple simultaneous clients:

- **TUI + CLI**: TUI subscribes to events; CLI commands trigger state changes that broadcast to the TUI
- **Multiple TUIs**: All stay in sync via event broadcasts
- **Event-driven updates**: No polling required for job state changes

The daemon is one loop on one thread: it waits for requests, exiting children and timers, and deals with them one at a time. Nothing in it blocks; a request that must wait, such as `stop`, is answered once its run has ended. Each subscriber has a bounded backlog; a subscriber that falls behind is disconnected. The TUI reconnects and reloads a fresh snapshot.

## Process Management

Jobs run in their own process groups (`setpgid`), allowing signals to be sent to the entire tree. When stopping a job:

1. The daemon accepts the request, marks the run `stopping`, and emits an event. The TUI receives a prompt acknowledgment and shows `stopping`.
2. Gob finds the root's descendants and everyone in its process group, then sends SIGTERM to the process group. `--force` uses SIGKILL; a second `--force` request escalates an ongoing graceful stop.
3. Gob waits up to 10 seconds for all of them to exit, then looks again and sends SIGKILL to survivors. Processes that appear only while the job is stopping, and outlive it, get 2 seconds. The direct child is reaped before gob reports `stopped`.
4. If verification fails, the job remains `stopping`, exposes `stop_error` in job responses, and emits a failure event. Another stop request can retry, and the job becomes `stopped` by itself if the survivors end later. The CLI `gob stop` waits for verified completion or an error.

Stop, restart, shutdown, and crash recovery share this termination path. Once gob has reaped the direct child, it stops signaling the process group, because the operating system may reuse that ID; it keeps signaling the descendants it captured, after checking each one's start time. Process groups led by a known member count as part of the job, so a child whose parent died before gob saw them together is still found. A process that leaves both its parent and its group before gob looks is not. Gob does not claim containment of arbitrary escaped processes.

## Job Output

The daemon writes job output to log files, and clients tail those files directly:

1. Daemon spawns job and captures stdout/stderr
2. Daemon writes to log files continuously
3. Clients request job metadata (includes log paths)
4. Clients tail log files directly

Log files are removed when the job is removed (`gob remove`).

## State Management

- **SQLite persistence**: All job and run metadata stored in `state.db`
- **Crash recovery**: Unclean shutdowns detected via `shutdown_clean` flag
- **Orphan handling**: Orphaned processes killed on daemon restart
- **Log files persist**: Job output written continuously to disk in state directory

Jobs are children of the daemon process. If the daemon crashes, the database retains job metadata. On restart, the daemon:
1. Detects the unclean shutdown
2. Finds runs still marked as "running" in the database
3. Verifies if the processes still exist (checking PID and start time)
4. Terminates the trees of orphaned processes that match: SIGTERM, up to 2 seconds of grace, then SIGKILL and verification
5. Marks all runs as stopped

## Daemon Lifecycle

### Auto-start

When a client command runs:

1. Client attempts to connect to socket
2. If connection fails, client starts `gob daemon` command
3. The daemon runs in a session of its own and takes the lock; if another daemon holds it and serves, it leaves
4. Daemon opens database and runs migrations
5. Daemon performs crash recovery if previous shutdown was unclean
6. Daemon loads jobs and runs from database
7. Daemon creates socket and starts listening
8. Client retries connection
9. Client performs version check (see [Version Negotiation](version-negotiation.md))

### Graceful Shutdown

`gob shutdown` performs a clean shutdown:

1. Stops all running jobs (SIGTERM, then SIGKILL after timeout)
2. Verifies all child processes in each job's process tree have terminated
3. Sets `shutdown_clean = true` in database
4. Shuts down the daemon

Job history and log files are preserved.

The daemon also shuts down gracefully when it receives SIGTERM or SIGINT:

1. Requests and waits for stop verification for all running jobs
2. Records completed runs as `stopped`
3. Sets `shutdown_clean = true` only if no unverified runs remain; otherwise crash recovery remains enabled
4. Closes database and removes socket/PID files

### Signal Handling

The daemon handles SIGTERM and SIGINT for graceful shutdown, cleaning up resources before exit.

## Database Schema

The SQLite database (`state.db`) contains three tables:

- **daemon_state**: Key-value store for daemon metadata (`instance_id`, `shutdown_clean`)
- **jobs**: Job definitions (ID, command, workdir, statistics)
- **runs**: Run history (ID, job reference, PID, status, exit code, timestamps)

See [`gob/store/migrations.blood`](../gob/store/migrations.blood) for the schema and its migrations.

## Limitations

- **Unix-only**: Windows not supported
- **Unbounded logs**: Job logs can grow without limit
- **No automatic restart**: Jobs don't restart automatically after daemon restart (they remain stopped)
