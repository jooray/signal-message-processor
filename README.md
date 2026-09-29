# signal-message-processor

A Signal message processor for handling group messages and attachments. See
[`SPECIFICATION.md`](SPECIFICATION.md) for full behavior and design notes.

<!-- jooray-links:start -->
### More from me

**Related projects**

- [signal-summarizer](https://github.com/jooray/signal-summarizer): AI summaries of Signal groups, runnable locally
- [signal-monitoring](https://github.com/jooray/signal-monitoring): server monitoring with signal-cli notifications
- [simple-signal-rest-send](https://github.com/jooray/simple-signal-rest-send): a simple REST API for sending Signal notifications
- [ha-simplex](https://github.com/jooray/ha-simplex): SimpleX notifications for Home Assistant
- [simplex-ws-docker](https://github.com/jooray/simplex-ws-docker): Docker image for the SimpleX chat WebSocket bot interface

**Full project showcase:** Part of [Signal Summarizer](https://juraj.bednar.io/showcase/#AI-04) in my project showcase, or [all my projects](https://juraj.bednar.io/showcase/).

I write about building things on [my blog](https://juraj.bednar.io/en/blog-en/). I also wrote a cypherpunk novel, [Tamers of Entropy](https://tamersofentropy.net/), and there is a [trailer](https://tamersofentropy.net/#trailer).
<!-- jooray-links:end -->

## Requirements

- Python 3.9 or newer
- [`signal-cli`](https://github.com/AsamK/signal-cli) on `PATH`
- Linux with cgroups v2 if you want to use `run.sh` to constrain resource
  usage; on other systems run `signal_message_processor.py` directly.

## Setup (uv — recommended)

This project uses [uv](https://docs.astral.sh/uv/) as its primary package
manager. `uv.lock` is committed and is the source of truth for reproducible
installs.

```sh
# install the right Python (optional — uv will fetch it automatically on sync)
uv python install 3.9

# create .venv and install dependencies from uv.lock
uv sync

# run the processor
uv run python signal_message_processor.py --config config.json --log-level DEBUG

# add a dependency
uv add some-package
```

## Setup (Poetry — alternative)

`pyproject.toml` is standards-compliant ([PEP 621]) so Poetry 2.0+ also works:

```sh
poetry install
poetry add some-package
poetry run python signal_message_processor.py --config config.json --log-level DEBUG
```

**Caveat:** only `uv.lock` is committed. Poetry users will resolve dependencies
fresh and may end up with different transitive versions than uv users. If you
need reproducibility, use uv.

[PEP 621]: https://peps.python.org/pep-0621/

## Configuration

Copy `config.json.sample` to `config.json` and edit it. See
[`SPECIFICATION.md`](SPECIFICATION.md) for the available options and the
expected database schema (`schema.sql`).

## Automatic identity trust

When a sender rotates their Signal identity key, signal-cli marks them
`UNTRUSTED` and **silently drops every message from them** — nothing is logged,
nothing is queued for retry, and the loss is permanent, because failed
decryptions are never re-delivered. For an archival logger that is strictly
worse than trusting a rotated key.

The processor therefore sweeps `listIdentities` at startup and every 15 minutes,
and trusts anything `UNTRUSTED`. Set `identitySweepInterval` (seconds) in
`config.json` to change the period.

## Running under a cgroup

`signal-cli` can be CPU-hungry. On Linux with cgroups v2, `initialize_cgroup.sh`
(run once as root) creates a `signal_cli_cgroup` with CPU and memory limits, and
`run.sh` launches the processor and moves it into that cgroup. `run.sh` also
writes a PID file and refuses to start a second copy.

`run.sh` picks its Python runner automatically — `uv` if installed, else
`poetry`, else plain `python3`. Override with `RUNNER="uv run python" ./run.sh`.
