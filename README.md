# kunailog

Complete pipeline for analyzing kunai logs (event-based EDR) with compromise detection.

## Overview

`kunailog` is a forensic analysis tool for [kunai](https://github.com/kunai-project) logs, an open-source EDR (Endpoint Detection and Response) that captures system events in real-time. The project combines:

- **Rust Engine**: Optimized conversion, filtering, and detection for performance
- **Nushell Visualization**: Interactive data exploration
- **MISP IOC**: 488,105 indicators of compromise for known threat detection

## Architecture

```
kunailog/
├── src/                      # Rust code (main engine)
│   ├── main.rs              # Main CLI (to-parquet, filter-events, scan)
│   ├── engine.rs            # Detection engine (9 families)
│   ├── load.rs              # Data loading (parquet, ndjson, gz)
│   ├── report.rs            # Report generation (markdown, JSON, parquet)
│   ├── cfg.rs               # Configuration and rules
│   └── rules.rs             # Detection rules
├── *.nu                     # Nushell scripts (detection, filtering, conversion)
├── kunai_py/                # Python port (polars) for parity testing
├── kunai_rules/             # Detection rules (common pool + vendored submodules)
├── scripts/                 # Bash wrappers for Nushell scripts
├── tests/                   # Parity tests and validation
├── thrift/                  # Thrift Compact decoder (kunai format)
├── misp.iocs                # MISP IOC (88 MB, 488,105 IOC)
├── Cargo.toml               # Rust dependencies
└── README.md                # This file
```

## Installation

### Prerequisites

- **Rust** 1.70+ (for compiling the engine)
- **Nushell** 0.80+ (for visualization)
- **Python 3.8+** (for parity tests)

### Clone the repository

```bash
git clone https://github.com/pushou/kunailog.git
cd kunailog
```

### Compile the Rust engine

```bash
cargo build --release
```

The binary will be available at `target/release/nukunai_rust`.

## Usage

### Complete Pipeline with Rust

The complete pipeline is performed entirely with the Rust engine:

#### 1. Convert to Parquet

Convert kunai logs (`.gz` or `.jsonl`) to parquet format:

```bash
./target/release/nukunai_rust to-parquet <file.gz|jsonl>
```

**Options**:
- `--infer-schema <N>`: Schema inference lines (default: 200000)
- `--noflat`: Don't flatten data/info
- `-o, --output <file>`: Output parquet filename

**Example**:
```bash
./target/release/nukunai_rust to-parquet events.log.gz
# Output: events.log.parquet
```

#### 2. Filter Events

Filter events by type for analysis:

```bash
./target/release/nukunai_rust filter-events <file.parquet> -e <ids> -s
```

**Options**:
- `-e, --events <ids>`: CSV list of event_id to keep (e.g., `1,5,6`)
- `-s, --save`: Save result to parquet (name: `<stem>_<ids>.parquet`)
- `--infer-schema <N>`: Schema inference lines

**Example**:
```bash
# Filter events 1, 5, 6 and save
./target/release/nukunai_rust filter-events events.log.parquet -e 1,5,6 -s
# Output: events_1,5,6.parquet
```

#### 3. Compromise Detection

Analyze logs with the detection engine:

```bash
./target/release/nukunai_rust -I misp.iocs <file.parquet>
```

**Main options**:
- `-f, --family <family>`: Analyze a single family (execve, file_create, connect, send_data, dns_query, kill, bpf_prog_load, mmap_exec, prctl, ioc)
- `-n, --num <N>`: Number of lines displayed per family (default: 20)
- `-p, --profile <csv>`: Configuration profiles (dns, network, docker, elk, kube, all)
- `-I, --ioc <file>`: MISP IOC file (JSONL)
- `-x, --explore`: Interactive exploration mode

**Example**:
```bash
# Complete detection with MISP IOC
./target/release/nukunai_rust -I misp.iocs events.log.parquet

# Detection for a single family
./target/release/nukunai_rust -f connect -I misp.iocs events.log.parquet
```

### Visualization with Nushell

To explore data interactively:

```bash
# Explore a parquet file interactively (convert to Nushell values, then explore)
nu -c "polars open events.log.parquet | polars into-nu | explore"

# Or use polars commands directly for schema/shape/summary
nu -c "polars open events.log.parquet | polars schema"
nu -c "polars open events.log.parquet | polars shape"
nu -c "polars open events.log.parquet | polars summary"

# Explore detection results
nu -c "polars open scanresult20261218_102049/detections_connect.parquet | polars into-nu | explore"
```

### Complete Example: End-to-End Pipeline

```bash
# 1. Convert kunai file to parquet
./target/release/nukunai_rust to-parquet /path/to/kunai/events.log.gz
# → events.log.parquet (18 MB)

# 2. Filter network events (connect=1, send_data=5)
./target/release/nukunai_rust filter-events events.log.parquet -e 1,5 -s
# → events_1,5.parquet

# 3. Analyze with compromise detection
./target/release/nukunai_rust -I misp.iocs events_1,5.parquet
# → scanresult20261218_103045/
#   ├── kunai_connect34_send_data29.md
#   ├── kunai_connect34_send_data29.json
#   ├── detections_connect.parquet
#   └── detections_send_data.parquet

# 4. Explore results interactively
nu -c "polars open scanresult20261218_103045/detections_connect.parquet | polars into-nu | explore"
```

**Performance** (with `misp.iocs` of 88 MB):
- **Conversion**: ~44s for a 44 MB file
- **Filtering**: <1s
- **Detection**: 7.4s for an 18 MB file

## Detection Families

The engine detects 9 compromise families:

1. **execve**: Suspicious process execution
2. **file_create**: File creation in temporary directories
3. **connect**: Outbound network connections to suspicious destinations
4. **send_data**: Data exfiltration to external destinations
5. **dns_query**: DNS queries to malicious domains
6. **kill**: Suspicious signal sending between processes
7. **bpf_prog_load**: Suspicious BPF (eBPF) program loading
8. **mmap_exec**: Code execution from memory
9. **prctl**: Process property modifications (dumpable, no_new_privs)
10. **ioc**: Matching with MISP IOC (hash, IP, domain)

## MISP IOC

The `misp.iocs` file contains 488,105 indicators of compromise retrieved from:

- **MISP instance**: your own MISP instance (not included in this repository)
- **ANSSI feed**: `misp.cert.ssi.gouv.fr` (public feed)

### Distribution by type

| Type | Count |
|------|--------|
| domain | 278,921 |
| ip-dst | 191,204 |
| sha256 | 8,906 |
| md5 | 4,238 |
| hostname | 2,719 |
| sha1 | 2,117 |

### Generating IOC

To generate `misp.iocs` from your own MISP instance:

1. **Install pykunai**:

```bash
uv tool install pykunai
```

2. **Create a configuration file** (`config.toml`):

```toml
[misp]
url = "https://your-misp-instance.fr"
api_key = "YOUR_API_KEY_HERE"
ssl = false
enable = true

# Optional: add public feeds
[[misp-feeds]]
name = "CIRCL OSINT Feed"
url = "https://www.circl.lu/doc/misp/feed-osint/"
enable = true

[[misp-feeds]]
name = "ANSSI Feed"
url = "https://misp.cert.ssi.gouv.fr/feed-misp/"
enable = true
```

3. **Generate the IOC file**:

```bash
misp-to-kunai -c config.toml -l 2000 --all -o misp.iocs
```

**Note**: Replace `YOUR_API_KEY_HERE` with your actual MISP API key. The API key can be found in your MISP instance under "Automation" → "List keys" or "Sync actions" → "List keys".

**Note**: The `misp.iocs` file is not included in this repository (88 MB, gitignored). You must generate it yourself using the command above.

## Performance

### Version comparison

With `misp.iocs` file (88 MB, 488,105 IOC):

| Operation | Version | Time | RAM |
|-----------|---------|------|-----|
| Convert .gz → .parquet | Rust | 44s | ~500 MB |
| Filtering | Rust | <1s | ~500 MB |
| Detection (.parquet) | Rust | 7.4s | ~500 MB |
| Detection (.gz) | Rust | 5m57s | 2.8 GB |

### Recommendations

1. **Always convert to parquet** before analysis (44s conversion for 5min gain)
2. **Filter events** before detection to reduce analysis volume
3. **Limit the number of families** analyzed with `-f` for targeted analysis

## Development

### Compile and test

```bash
# Compile
cargo build --release

# Run tests
cargo test

# Verify parity with Nushell version
python3 tests/gen_parite_rust_nu.py
```

### Code structure

- **`src/main.rs`**: CLI entry point, argument handling (to-parquet, filter-events, scan)
- **`src/engine.rs`**: Detection engine, implementation of 9 families
- **`src/load.rs`**: Data loading (parquet, ndjson, gz)
- **`src/report.rs`**: Report generation (markdown, JSON, parquet)
- **`src/cfg.rs`**: Configuration, rules, allowlists
- **`src/rules.rs`**: Detection rules by family

### Parity tests

The project includes tests to verify parity between the Rust and Nushell versions:

```bash
# Generate parity contract
python3 tests/gen_parite_rust_nu.py

# Verify parity
python3 tests/check_parite_rust_nu.py
```

## Historical Nushell Version

The Nushell scripts (`*.nu`) are the historical version of the project, now integrated into the main repository. They are preserved for:

- **Reference**: Comparison with the Rust version
- **Compatibility**: Existing scripts that depend on the Nushell version
- **Development**: Parity tests and validation

The Nushell version is no longer actively developed. The Rust version is the reference for all operations (conversion, filtering, detection).

The original `nukunai` repository has been archived. See `NUKUNAI_README.md` for the original Nushell documentation.

## License

MIT

## Author

**pouchou**

## Acknowledgments

- [kunai-project](https://github.com/kunai-project) for the kunai EDR
- [MISP](https://www.misp-project.org/) for the threat sharing platform
- [ANSSI](https://www.ssi.gouv.fr/) for the threat feed
- [Nushell](https://www.nushell.sh/) for the scripting shell
- [Polars](https://www.pola.rs/) for the dataframe library

---

**Note**: This project is a Rust port of the original [nukunai](https://github.com/pushou/nukunai) project, optimized for performance and scalability. All operations (conversion, filtering, detection) are performed by the Rust engine. Nushell is used only for interactive visualization of results.