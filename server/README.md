# VPN Server

A WireGuard-based VPN server with token-based authentication and session management.

## Project Structure

```
server/
├── cmd/                          # Command-line tools (future)
├── internal/                     # Private application code
│   ├── api/                      # HTTP API handlers
│   │   ├── dashboard.go          # Legacy dashboard (V1)
│   │   └── dashboard_v2.go       # Token-based dashboard (V2)
│   ├── auth/                     # Authentication logic
│   │   └── token.go              # JWT token generation/validation
│   ├── crypto/                   # Cryptographic operations
│   │   ├── crypto.go             # Key parsing utilities
│   │   └── keys.go               # Server key management
│   ├── storage/                  # Data persistence
│   │   ├── auth_store.go         # Token-based auth store (V2)
│   │   └── user_store.go         # Legacy user store (V1)
│   └── vpn/                      # VPN core functionality
│       ├── routing.go            # Network routing (NAT, IP forwarding)
│       ├── server.go             # Legacy VPN server (V1)
│       ├── server_v2.go          # Token-based VPN server (V2)
│       └── tun_device.go         # TUN device management
├── pkg/                          # Public libraries
│   └── config/                   # Configuration management
│       └── config.go             # CLI flags and env vars
├── .env                          # Environment configuration (gitignored)
├── .env.example                  # Example environment file
├── Dockerfile                    # Docker container definition
├── docker-compose.yml            # Docker Compose configuration
├── server_keys.json              # Persisted server keys (auto-generated)
├── users.db                      # SQLite database
└── README.md                     # This file
```

## Architecture

### V1 (Legacy)
- File-based user storage (`users.json`)
- Static client keys
- Basic authentication

### V2 (Current - Recommended)
- SQLite database (`users.db`)
- JWT token-based authentication
- Dynamic session management
- Multiple devices per user
- Session expiration and cleanup

## Configuration

All configuration is done via environment variables in `.env`:

```bash
# Required
VPN_JWT_SECRET=<your-secret>              # JWT signing secret
VPN_SERVER_PRIVATE_KEY=<base64-key>       # Server WireGuard private key

# Optional (with defaults)
VPN_SERVER_KEYS_FILE=server_keys.json     # Server key persistence
VPN_USERS_DB_FILE=users.db                # SQLite database path
VPN_PORT=51820                            # UDP port
VPN_SERVER_IP=10.0.0.1                    # Server VPN IP
VPN_DASHBOARD_PORT=8080                   # HTTP API port
```

See `.env.example` for all available options.

## API Endpoints

### Authentication
- `POST /api/register` - Register new user
- `POST /api/login` - Login and get tokens
- `POST /api/refresh_token` - Refresh access token

### VPN Management
- `POST /api/connect` - Create VPN session (requires auth token)
- `POST /api/disconnect` - Deactivate session
- `GET /api/sessions` - List user's active sessions

## Database Schema

### users
- `id` - Primary key
- `username` - Unique username
- `password_hash` - Bcrypt password hash
- `created_at` - Registration timestamp

### vpn_sessions
- `id` - Primary key
- `user_id` - Foreign key to users
- `session_id` - Unique session identifier
- `device_name` - Device name (optional)
- `device_id` - Device ID (optional)
- `client_public_key` - WireGuard public key
- `client_private_key` - WireGuard private key (encrypted)
- `assigned_ip` - VPN IP address (10.0.x.y)
- `created_at` - Session creation time
- `expires_at` - Session expiration time
- `last_handshake` - Last WireGuard handshake
- `is_active` - Active status

### tokens
- `id` - Primary key
- `user_id` - Foreign key to users
- `refresh_token_hash` - Hashed refresh token
- `expires_at` - Token expiration
- `created_at` - Token creation time

## IP Address Allocation

Sessions use the format `10.0.{user_id}.{session_num}`:
- User 1, Session 1: `10.0.1.1`
- User 1, Session 2: `10.0.1.2`
- User 2, Session 1: `10.0.2.1`

## Security Features

- Bcrypt password hashing
- JWT token-based authentication
- Refresh token rotation
- Session expiration (24 hours default)
- Maximum 10 sessions per user
- Secure key generation using crypto/rand

## Development

### Build
```bash
go build -o vpnserver.exe .
```

### Run
```bash
./vpnserver.exe
```

### Generate Keys
```bash
# Generate server keypair
./vpnserver.exe genkey

# Generate JWT secret
# PowerShell:
$bytes = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes); [Convert]::ToBase64String($bytes)
```

### Interactive Commands
Once running, the server accepts commands:
- `stats` - Show WireGuard statistics
- `sessions` - List active VPN sessions
- `cleanup` - Remove expired sessions
- `exit` - Shutdown server

## Docker Deployment

```bash
# Build image
docker build -t vpn-server .

# Run with docker-compose
docker-compose up -d
```

## Testing

Test the API with the provided PowerShell script:
```bash
./test_api.ps1
```

## License

Private project - All rights reserved
