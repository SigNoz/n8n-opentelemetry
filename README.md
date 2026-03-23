# n8n Execution Poller with OpenTelemetry

A Docker-based polling service that monitors n8n workflow executions and exports telemetry data to OpenTelemetry-compatible backends 

## Overview

This service continuously polls your n8n instance for completed workflow executions and exports detailed trace data including:
- Workflow execution metadata (status, timing, mode)
- Individual node execution spans with timing and relationships
- Error tracking and retry information
- Full execution lineage and dependencies

## Prerequisites

- Docker and Docker Compose installed
- An n8n instance with API access enabled
- An OpenTelemetry-compatible backend 
- n8n API key

## Quick Start

### 1. Clone and Configure

```bash
# Copy the example environment file
cp .env.example .env

# Create data directory for persistence
mkdir -p ./data
```

### 2. Edit Configuration

Open [.env](.env) and configure the following required variables:

```env
# n8n Configuration
N8N_HOST=https://your-n8n-instance.example.com
N8N_API_KEY=your_api_key_here

# OpenTelemetry Configuration
OTEL_EXPORTER_OTLP_ENDPOINT=https://your-otel-endpoint.example.com/v1/traces
OTEL_EXPORTER_OTLP_HEADERS=signoz-ingestion-key=your_signoz_key_here
```

#### Required Environment Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `N8N_HOST` | Your n8n instance URL (without trailing slash) | `https://n8n.example.com` |
| `N8N_API_KEY` | API key from n8n (Settings → API) | `n8n_api_xxxxx` |
| `OTEL_EXPORTER_OTLP_ENDPOINT` | OTLP endpoint URL | `https://ingest.signoz.io:443/v1/traces` |
| `OTEL_EXPORTER_OTLP_HEADERS` | Authentication headers for OTLP endpoint | `signoz-ingestion-key=abc123` |

#### Optional Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `OTEL_SERVICE_NAME` | `n8n-cloud` | Service name in traces |
| `POLL_INTERVAL_SECONDS` | `60` | How often to poll for new executions |
| `MAX_RETRIES` | `5` | Number of retries for failed API calls |
| `CURSOR_FILE` | `/app/data/last_execution_id.txt` | File to store last processed execution ID |

### 3. Run with Docker Compose

```bash
# Build and start the service
docker-compose up -d

# View logs
docker-compose logs -f

# Stop the service
docker-compose down
```

The service will:
1. Start polling your n8n instance at the configured interval
2. Process new executions since the last run
3. Export trace data to your OpenTelemetry backend
4. Persist the last processed execution ID to resume after restarts

## Data Persistence

The poller stores the last processed execution ID in `./data/last_execution_id.txt`. This ensures that:
- After a restart, polling continues from where it left off
- No executions are processed twice
- No executions are missed

The `./data` directory is mounted as a Docker volume and persists across container restarts.

## Configuration Examples

### SigNoz Cloud

```env
OTEL_EXPORTER_OTLP_ENDPOINT=https://ingest.signoz.io:443/v1/traces
OTEL_EXPORTER_OTLP_HEADERS=signoz-ingestion-key=your_key_here
OTEL_SERVICE_NAME=n8n-workflows
```

### Self-Hosted OpenTelemetry Collector

```env
OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4318/v1/traces
OTEL_EXPORTER_OTLP_HEADERS=
OTEL_SERVICE_NAME=n8n-workflows
```

## Monitoring and Logs

### View Real-Time Logs

```bash
docker-compose logs -f n8n-poller
```

### Check Container Status

```bash
docker-compose ps
```

### Restart the Service

```bash
docker-compose restart
```

## Trace Data Structure

### Parent Span (Workflow Execution)
- **Name**: `n8n.{workflow_name}`
- **Attributes**:
  - `n8n.execution.id` - Unique execution ID
  - `n8n.execution.status` - success, error, or canceled
  - `n8n.execution.mode` - manual, trigger, webhook, etc.
  - `n8n.workflow.id` - Workflow identifier
  - `n8n.workflow.name` - Human-readable workflow name
  - `n8n.execution.retry_of` - Original execution ID if this is a retry
  - `n8n.execution.error.message` - Error message (if failed)
  - `n8n.execution.error.node` - Node that caused the error (if failed)

### Child Spans (Node Executions)
- **Name**: `n8n.node.{node_name}`
- **Attributes**:
  - `n8n.node.name` - Node name
  - `n8n.node.type` - Node type (HTTP Request, Set, IF, etc.)
  - `n8n.node.status` - Node execution status
  - `n8n.node.duration_ms` - Execution time in milliseconds
  - `n8n.node.execution_index` - Order of execution
  - `n8n.node.run_index` - Iteration index (for loops)
  - `n8n.node.source` - Previous node that triggered this one

## Troubleshooting

### Service won't start

Check your [.env](.env) file has all required variables set:
```bash
docker-compose config
```

### No traces appearing in backend

1. Verify OTLP endpoint is reachable:
   ```bash
   docker-compose exec n8n-poller ping your-otel-endpoint.com
   ```

2. Check logs for export errors:
   ```bash
   docker-compose logs n8n-poller | grep -i error
   ```

3. Verify authentication headers are correct

### Duplicate executions being processed

The cursor file may be corrupted. Reset it:
```bash
rm ./data/last_execution_id.txt
docker-compose restart
```

### API rate limiting

Increase the poll interval:
```env
POLL_INTERVAL_SECONDS=120
```

## Development

### Running Locally (without Docker)

```bash
# Create virtual environment
python -m venv .venv
source .venv/bin/activate  # On Windows: .venv\Scripts\activate

# Install dependencies
pip install -r requirements.txt

# Copy and configure environment
cp .env.example .env
# Edit .env with your settings

# Run the poller
python poller.py
```

### Project Structure

```
.
├── poller.py           # Main polling logic and n8n API client
├── otel.py             # OpenTelemetry trace exporter
├── requirements.txt    # Python dependencies
├── Dockerfile          # Container image definition
├── docker-compose.yml  # Docker Compose configuration
├── .env.example        # Example environment variables
├── .env                # Your configuration (git-ignored)
└── data/               # Persistent cursor storage
    └── last_execution_id.txt
```

## How It Works

1. **Polling**: Service polls n8n API every `POLL_INTERVAL_SECONDS` for new executions with status: success, error, or canceled
2. **Cursor Tracking**: Stores last processed execution ID to avoid reprocessing
3. **Execution Fetching**: Retrieves full execution details including node-level data
4. **Trace Building**: Constructs OpenTelemetry spans:
   - Parent span for overall workflow execution
   - Child spans for each node execution with proper timing relationships
5. **Export**: Sends traces to configured OTLP endpoint
6. **Persistence**: Saves cursor after each successful processing

## Security Considerations

- Never commit [.env](.env) files to version control (already in [.gitignore](.gitignore))
- Use read-only n8n API keys when possible
- Secure your OTLP endpoint with proper authentication
- Run the container with minimal privileges in production

## Support

For issues or questions:
- Check the logs: `docker-compose logs -f`
- Review the [troubleshooting section](#troubleshooting) above
- Open an issue in the repository
