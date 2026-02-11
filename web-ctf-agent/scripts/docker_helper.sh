#!/bin/bash
# Docker Helper — Build, run, and clean up CTF challenge containers
#
# Usage:
#   ./docker_helper.sh build /path/to/challenge [image-name]
#   ./docker_helper.sh run [image-name] [port]
#   ./docker_helper.sh stop [container-name]
#   ./docker_helper.sh logs [container-name]
#   ./docker_helper.sh clean [container-name]

set -e

COMMAND="${1:-help}"
DEFAULT_IMAGE="ctf-challenge"
DEFAULT_CONTAINER="ctf-test"
DEFAULT_PORT="3000"

case "$COMMAND" in
    build)
        CHALLENGE_DIR="${2:-.}"
        IMAGE="${3:-$DEFAULT_IMAGE}"
        echo "[*] Building Docker image '$IMAGE' from $CHALLENGE_DIR..."
        docker build -t "$IMAGE" "$CHALLENGE_DIR"
        echo "[+] Build complete."
        ;;

    run)
        IMAGE="${2:-$DEFAULT_IMAGE}"
        PORT="${3:-$DEFAULT_PORT}"
        CONTAINER="${4:-$DEFAULT_CONTAINER}"

        # Stop existing container if running
        docker stop "$CONTAINER" 2>/dev/null || true
        docker rm "$CONTAINER" 2>/dev/null || true

        echo "[*] Starting container '$CONTAINER' on port $PORT..."
        docker run -d -p "$PORT:$PORT" --name "$CONTAINER" "$IMAGE"

        echo "[*] Waiting for server to start..."
        sleep 3

        # Verify it's running
        if curl -s -o /dev/null -w "%{http_code}" "http://localhost:$PORT" | grep -qE "200|301|302"; then
            echo "[+] Server is running at http://localhost:$PORT"
        else
            echo "[!] Server might not be ready yet. Check logs with: $0 logs"
        fi
        ;;

    stop)
        CONTAINER="${2:-$DEFAULT_CONTAINER}"
        echo "[*] Stopping container '$CONTAINER'..."
        docker stop "$CONTAINER" 2>/dev/null || echo "[!] Container not running"
        ;;

    logs)
        CONTAINER="${2:-$DEFAULT_CONTAINER}"
        docker logs "$CONTAINER" 2>&1 | tail -50
        ;;

    clean)
        CONTAINER="${2:-$DEFAULT_CONTAINER}"
        echo "[*] Stopping and removing container '$CONTAINER'..."
        docker stop "$CONTAINER" 2>/dev/null || true
        docker rm "$CONTAINER" 2>/dev/null || true
        echo "[+] Cleaned up."
        ;;

    help|*)
        echo "Docker Helper for CTF Challenges"
        echo ""
        echo "Usage:"
        echo "  $0 build <challenge-dir> [image-name]   Build the Docker image"
        echo "  $0 run [image-name] [port] [name]       Run the container"
        echo "  $0 stop [container-name]                 Stop the container"
        echo "  $0 logs [container-name]                 Show container logs"
        echo "  $0 clean [container-name]                Stop and remove container"
        echo ""
        echo "Defaults: image=$DEFAULT_IMAGE, container=$DEFAULT_CONTAINER, port=$DEFAULT_PORT"
        ;;
esac
