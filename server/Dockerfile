# ── Stage 1: build ────────────────────────────────────────────────────────────
FROM golang:1.24-alpine AS builder

# git is needed by `go mod download` for VCS-stamped modules
RUN apk add --no-cache git

WORKDIR /src

COPY go.mod go.sum ./
RUN go mod download

# Copy only Go source files (wintun.dll and the client are excluded by .dockerignore)
COPY *.go ./

# Static binary — no libc dependency in the runtime image
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o vpnserver .

# ── Stage 2: runtime ──────────────────────────────────────────────────────────
FROM alpine:3.20

# iptables  → NAT / MASQUERADE rules (routing.go)
# iproute2  → `ip addr add` / `ip link set` (tun_device.go)
RUN apk add --no-cache iptables iproute2

WORKDIR /app
COPY --from=builder /src/vpnserver .

# WireGuard UDP tunnel
EXPOSE 51820/udp
# HTTP dashboard
EXPOSE 8080/tcp

ENTRYPOINT ["/app/vpnserver"]
