# Use Python 3.10 slim image for smaller size
FROM python:3.10-slim

# Set working directory
WORKDIR /app

# Install dependencies first (better caching)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY poller.py .
COPY otel.py .

# Create directory for cursor file persistence
RUN mkdir -p /app/data

# Set environment variable for cursor file location
ENV CURSOR_FILE=/app/data/last_execution_id.txt

# Run the poller
CMD ["python", "poller.py"]
