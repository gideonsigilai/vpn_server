package server

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"log"
	"sync"
	"time"

	"golang.org/x/crypto/bcrypt"
	_ "modernc.org/sqlite"
)

// UserV2 represents a user in the V2 schema
type UserV2 struct {
	ID           int64     `json:"id"`
	Username     string    `json:"username"`
	PasswordHash string    `json:"-"`
	CreatedAt    time.Time `json:"created_at"`
}

// VPNSession represents an active VPN session
type VPNSession struct {
	ID               int64      `json:"id"`
	UserID           int64      `json:"user_id"`
	SessionID        string     `json:"session_id"`
	DeviceName       string     `json:"device_name,omitempty"`
	DeviceID         string     `json:"device_id,omitempty"`
	ClientPublicKey  string     `json:"client_public_key"`
	ClientPrivateKey string     `json:"client_private_key"`
	AssignedIP       string     `json:"assigned_ip"`
	CreatedAt        time.Time  `json:"created_at"`
	ExpiresAt        time.Time  `json:"expires_at"`
	LastHandshake    *time.Time `json:"last_handshake,omitempty"`
	IsActive         bool       `json:"is_active"`
}

// RefreshTokenRecord represents a stored refresh token
type RefreshTokenRecord struct {
	ID               int64
	UserID           int64
	RefreshTokenHash string
	ExpiresAt        time.Time
	CreatedAt        time.Time
}

// AuthStoreV2 handles authentication and session management
type AuthStoreV2 struct {
	db        *sql.DB
	mu        sync.Mutex
	jwtSecret string
}

// NewAuthStoreV2 creates a new V2 auth store
func NewAuthStoreV2(dbPath string, jwtSecret string) (*AuthStoreV2, error) {
	if dbPath == "" {
		return nil, errors.New("db path is empty")
	}
	if jwtSecret == "" {
		return nil, errors.New("jwt secret is empty")
	}

	dsn := fmt.Sprintf("file:%s?mode=rwc&_pragma=busy_timeout(5000)", dbPath)
	db, err := sql.Open("sqlite", dsn)
	if err != nil {
		return nil, fmt.Errorf("open sqlite: %w", err)
	}

	if err := db.Ping(); err != nil {
		_ = db.Close()
		return nil, fmt.Errorf("sqlite ping: %w", err)
	}

	store := &AuthStoreV2{
		db:        db,
		jwtSecret: jwtSecret,
	}

	if err := store.migrate(context.Background()); err != nil {
		_ = db.Close()
		return nil, err
	}

	return store, nil
}

// migrate creates database schema
func (s *AuthStoreV2) migrate(ctx context.Context) error {
	const schema = `
CREATE TABLE IF NOT EXISTS users (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	username TEXT UNIQUE NOT NULL,
	password_hash TEXT NOT NULL,
	plan TEXT DEFAULT 'Pro',
	created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS tokens (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	user_id INTEGER NOT NULL,
	refresh_token_hash TEXT NOT NULL,
	expires_at INTEGER NOT NULL,
	created_at INTEGER NOT NULL,
	FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS vpn_sessions (
	id INTEGER PRIMARY KEY AUTOINCREMENT,
	user_id INTEGER NOT NULL,
	session_id TEXT UNIQUE NOT NULL,
	device_name TEXT,
	device_id TEXT,
	client_public_key TEXT NOT NULL,
	client_private_key TEXT NOT NULL,
	assigned_ip TEXT NOT NULL,
	created_at INTEGER NOT NULL,
	expires_at INTEGER,
	last_handshake INTEGER,
	is_active BOOLEAN DEFAULT 1,
	FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS client_settings (
	user_id INTEGER PRIMARY KEY,
	threat_protection BOOLEAN NOT NULL DEFAULT 1,
	ad_block BOOLEAN NOT NULL DEFAULT 1,
	malware_block BOOLEAN NOT NULL DEFAULT 1,
	tracker_block BOOLEAN NOT NULL DEFAULT 1,
	updated_at INTEGER NOT NULL,
	FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_tokens_user_id ON tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_tokens_hash ON tokens(refresh_token_hash);
CREATE INDEX IF NOT EXISTS idx_sessions_user_id ON vpn_sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_session_id ON vpn_sessions(session_id);
CREATE INDEX IF NOT EXISTS idx_sessions_active ON vpn_sessions(is_active);
`

	if _, err := s.db.ExecContext(ctx, schema); err != nil {
		return fmt.Errorf("migrate schema: %w", err)
	}

	// Safely add plan column if migrating an older database
	_, _ = s.db.ExecContext(ctx, "ALTER TABLE users ADD COLUMN plan TEXT DEFAULT 'Pro'")

	return nil
}

// Register creates a new user
func (s *AuthStoreV2) Register(username, password string) (*UserV2, *TokenPair, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	ctx := context.Background()
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, nil, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback() }()

	// Check if username exists
	var exists int
	err = tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM users WHERE username=?`, username).Scan(&exists)
	if err != nil {
		return nil, nil, fmt.Errorf("check username: %w", err)
	}
	if exists > 0 {
		return nil, nil, fmt.Errorf("username already taken")
	}

	// Hash password
	hash, err := bcrypt.GenerateFromPassword([]byte(password), bcrypt.DefaultCost)
	if err != nil {
		return nil, nil, fmt.Errorf("hash password: %w", err)
	}

	// Insert user
	result, err := tx.ExecContext(ctx, `
		INSERT INTO users (username, password_hash, created_at)
		VALUES (?, ?, ?)
	`, username, string(hash), time.Now().Unix())
	if err != nil {
		return nil, nil, fmt.Errorf("insert user: %w", err)
	}

	userID, err := result.LastInsertId()
	if err != nil {
		return nil, nil, fmt.Errorf("get user id: %w", err)
	}

	// Generate tokens
	tokens, err := GenerateTokenPair(userID, username, s.jwtSecret)
	if err != nil {
		return nil, nil, fmt.Errorf("generate tokens: %w", err)
	}

	// Store refresh token
	tokenHash := HashRefreshToken(tokens.RefreshToken)
	expiresAt := time.Now().Add(RefreshTokenLifetime)
	_, err = tx.ExecContext(ctx, `
		INSERT INTO tokens (user_id, refresh_token_hash, expires_at, created_at)
		VALUES (?, ?, ?, ?)
	`, userID, tokenHash, expiresAt.Unix(), time.Now().Unix())
	if err != nil {
		return nil, nil, fmt.Errorf("store refresh token: %w", err)
	}

	if err := tx.Commit(); err != nil {
		return nil, nil, fmt.Errorf("commit tx: %w", err)
	}

	user := &UserV2{
		ID:        userID,
		Username:  username,
		CreatedAt: time.Now(),
	}

	return user, tokens, nil
}

// Login verifies credentials and returns tokens
func (s *AuthStoreV2) Login(username, password string) (*UserV2, *TokenPair, error) {
	ctx := context.Background()

	var user UserV2
	var createdAtUnix int64
	err := s.db.QueryRowContext(ctx, `
		SELECT id, username, password_hash, created_at
		FROM users WHERE username=?
	`, username).Scan(&user.ID, &user.Username, &user.PasswordHash, &createdAtUnix)

	if errors.Is(err, sql.ErrNoRows) {
		return nil, nil, fmt.Errorf("invalid credentials")
	}
	if err != nil {
		return nil, nil, fmt.Errorf("query user: %w", err)
	}

	// Verify password
	if err := bcrypt.CompareHashAndPassword([]byte(user.PasswordHash), []byte(password)); err != nil {
		return nil, nil, fmt.Errorf("invalid credentials")
	}

	// Generate tokens
	tokens, err := GenerateTokenPair(user.ID, user.Username, s.jwtSecret)
	if err != nil {
		return nil, nil, fmt.Errorf("generate tokens: %w", err)
	}

	// Store refresh token
	tokenHash := HashRefreshToken(tokens.RefreshToken)
	expiresAt := time.Now().Add(RefreshTokenLifetime)
	_, err = s.db.ExecContext(ctx, `
		INSERT INTO tokens (user_id, refresh_token_hash, expires_at, created_at)
		VALUES (?, ?, ?, ?)
	`, user.ID, tokenHash, expiresAt.Unix(), time.Now().Unix())
	if err != nil {
		return nil, nil, fmt.Errorf("store refresh token: %w", err)
	}

	user.CreatedAt = time.Unix(createdAtUnix, 0)
	user.PasswordHash = ""

	return &user, tokens, nil
}

// RefreshToken validates refresh token and returns new tokens
func (s *AuthStoreV2) RefreshToken(refreshToken string) (*TokenPair, error) {
	ctx := context.Background()
	tokenHash := HashRefreshToken(refreshToken)

	var record RefreshTokenRecord
	var expiresAtUnix int64
	err := s.db.QueryRowContext(ctx, `
		SELECT id, user_id, expires_at
		FROM tokens
		WHERE refresh_token_hash=? AND expires_at > ?
	`, tokenHash, time.Now().Unix()).Scan(&record.ID, &record.UserID, &expiresAtUnix)

	if errors.Is(err, sql.ErrNoRows) {
		return nil, fmt.Errorf("invalid or expired refresh token")
	}
	if err != nil {
		return nil, fmt.Errorf("query refresh token: %w", err)
	}

	record.ExpiresAt = time.Unix(expiresAtUnix, 0)

	// Get username
	var username string
	err = s.db.QueryRowContext(ctx, `SELECT username FROM users WHERE id=?`, record.UserID).Scan(&username)
	if err != nil {
		return nil, fmt.Errorf("query username: %w", err)
	}

	// Generate new tokens
	tokens, err := GenerateTokenPair(record.UserID, username, s.jwtSecret)
	if err != nil {
		return nil, fmt.Errorf("generate tokens: %w", err)
	}

	// Delete old refresh token
	_, err = s.db.ExecContext(ctx, `DELETE FROM tokens WHERE id=?`, record.ID)
	if err != nil {
		log.Printf("Warning: failed to delete old refresh token: %v", err)
	}

	// Store new refresh token
	newTokenHash := HashRefreshToken(tokens.RefreshToken)
	expiresAt := time.Now().Add(RefreshTokenLifetime)
	_, err = s.db.ExecContext(ctx, `
		INSERT INTO tokens (user_id, refresh_token_hash, expires_at, created_at)
		VALUES (?, ?, ?, ?)
	`, record.UserID, newTokenHash, expiresAt.Unix(), time.Now().Unix())
	if err != nil {
		return nil, fmt.Errorf("store new refresh token: %w", err)
	}

	return tokens, nil
}

// CreateSession creates a new VPN session
func (s *AuthStoreV2) CreateSession(userID int64, deviceName, deviceID string) (*VPNSession, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	ctx := context.Background()

	// Check session limit (max 10 per user)
	var activeCount int
	err := s.db.QueryRowContext(ctx, `
		SELECT COUNT(*) FROM vpn_sessions
		WHERE user_id=? AND is_active=1
	`, userID).Scan(&activeCount)
	if err != nil {
		return nil, fmt.Errorf("count sessions: %w", err)
	}
	if activeCount >= 10 {
		return nil, fmt.Errorf("maximum sessions reached (10)")
	}

	// Generate session ID
	sessionID, err := GenerateSessionID()
	if err != nil {
		return nil, fmt.Errorf("generate session id: %w", err)
	}

	// Generate WireGuard keypair
	keys, err := LoadOrGenerate("")
	if err != nil {
		return nil, fmt.Errorf("generate keys: %w", err)
	}

	// Calculate session number for this user
	var sessionNum int
	err = s.db.QueryRowContext(ctx, `
		SELECT COUNT(*) FROM vpn_sessions WHERE user_id=?
	`, userID).Scan(&sessionNum)
	if err != nil {
		return nil, fmt.Errorf("count user sessions: %w", err)
	}
	sessionNum++

	// Assign IP: 10.0.{user_id}.{session_num}
	userIPPart := int(userID % 254)
	if userIPPart == 0 {
		userIPPart = 254
	}
	sessionIPPart := sessionNum % 254
	if sessionIPPart == 0 {
		sessionIPPart = 254
	}
	assignedIP := fmt.Sprintf("10.0.%d.%d", userIPPart, sessionIPPart)

	// Create session
	expiresAt := time.Now().Add(SessionLifetime)
	_, err = s.db.ExecContext(ctx, `
		INSERT INTO vpn_sessions (
			user_id, session_id, device_name, device_id,
			client_public_key, client_private_key, assigned_ip,
			created_at, expires_at, is_active
		) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1)
	`, userID, sessionID, deviceName, deviceID,
		KeyToBase64(keys.PublicKey), KeyToBase64(keys.PrivateKey), assignedIP,
		time.Now().Unix(), expiresAt.Unix())
	if err != nil {
		return nil, fmt.Errorf("insert session: %w", err)
	}

	session := &VPNSession{
		UserID:           userID,
		SessionID:        sessionID,
		DeviceName:       deviceName,
		DeviceID:         deviceID,
		ClientPublicKey:  KeyToBase64(keys.PublicKey),
		ClientPrivateKey: KeyToBase64(keys.PrivateKey),
		AssignedIP:       assignedIP,
		CreatedAt:        time.Now(),
		ExpiresAt:        expiresAt,
		IsActive:         true,
	}

	return session, nil
}

// GetSession retrieves a session by ID
func (s *AuthStoreV2) GetSession(sessionID string) (*VPNSession, error) {
	ctx := context.Background()

	var session VPNSession
	var createdAtUnix, expiresAtUnix int64
	var lastHandshakeUnix sql.NullInt64

	err := s.db.QueryRowContext(ctx, `
		SELECT id, user_id, session_id, device_name, device_id,
		       client_public_key, client_private_key, assigned_ip,
		       created_at, expires_at, last_handshake, is_active
		FROM vpn_sessions
		WHERE session_id=?
	`, sessionID).Scan(
		&session.ID, &session.UserID, &session.SessionID,
		&session.DeviceName, &session.DeviceID,
		&session.ClientPublicKey, &session.ClientPrivateKey, &session.AssignedIP,
		&createdAtUnix, &expiresAtUnix, &lastHandshakeUnix, &session.IsActive,
	)

	if errors.Is(err, sql.ErrNoRows) {
		return nil, fmt.Errorf("session not found")
	}
	if err != nil {
		return nil, fmt.Errorf("query session: %w", err)
	}

	session.CreatedAt = time.Unix(createdAtUnix, 0)
	session.ExpiresAt = time.Unix(expiresAtUnix, 0)
	if lastHandshakeUnix.Valid {
		t := time.Unix(lastHandshakeUnix.Int64, 0)
		session.LastHandshake = &t
	}

	return &session, nil
}

// GetUserSessions returns all active sessions for a user
func (s *AuthStoreV2) GetUserSessions(userID int64) ([]*VPNSession, error) {
	ctx := context.Background()

	rows, err := s.db.QueryContext(ctx, `
		SELECT id, user_id, session_id, device_name, device_id,
		       client_public_key, assigned_ip,
		       created_at, expires_at, last_handshake, is_active
		FROM vpn_sessions
		WHERE user_id=? AND is_active=1
		ORDER BY created_at DESC
	`, userID)
	if err != nil {
		return nil, fmt.Errorf("query sessions: %w", err)
	}
	defer rows.Close()

	var sessions []*VPNSession
	for rows.Next() {
		var session VPNSession
		var createdAtUnix, expiresAtUnix int64
		var lastHandshakeUnix sql.NullInt64

		err := rows.Scan(
			&session.ID, &session.UserID, &session.SessionID,
			&session.DeviceName, &session.DeviceID,
			&session.ClientPublicKey, &session.AssignedIP,
			&createdAtUnix, &expiresAtUnix, &lastHandshakeUnix, &session.IsActive,
		)
		if err != nil {
			log.Printf("Warning: failed to scan session: %v", err)
			continue
		}

		session.CreatedAt = time.Unix(createdAtUnix, 0)
		session.ExpiresAt = time.Unix(expiresAtUnix, 0)
		if lastHandshakeUnix.Valid {
			t := time.Unix(lastHandshakeUnix.Int64, 0)
			session.LastHandshake = &t
		}

		sessions = append(sessions, &session)
	}

	return sessions, nil
}

// DeactivateSession marks a session as inactive
func (s *AuthStoreV2) DeactivateSession(sessionID string, userID int64) error {
	ctx := context.Background()

	result, err := s.db.ExecContext(ctx, `
		UPDATE vpn_sessions
		SET is_active=0
		WHERE session_id=? AND user_id=?
	`, sessionID, userID)
	if err != nil {
		return fmt.Errorf("deactivate session: %w", err)
	}

	rows, err := result.RowsAffected()
	if err != nil {
		return fmt.Errorf("check rows affected: %w", err)
	}
	if rows == 0 {
		return fmt.Errorf("session not found or not owned by user")
	}

	return nil
}

// CleanupExpiredSessions removes expired sessions and tokens, and returns the client public keys of deactivated sessions
func (s *AuthStoreV2) CleanupExpiredSessions() ([]string, error) {
	ctx := context.Background()
	now := time.Now().Unix()

	// Find sessions that are about to be deactivated
	rows, err := s.db.QueryContext(ctx, `
		SELECT client_public_key FROM vpn_sessions
		WHERE expires_at < ? AND is_active=1
	`, now)
	if err != nil {
		return nil, fmt.Errorf("query expiring sessions: %w", err)
	}
	defer rows.Close()

	var expiredKeys []string
	for rows.Next() {
		var key string
		if err := rows.Scan(&key); err == nil {
			expiredKeys = append(expiredKeys, key)
		}
	}

	// Deactivate expired sessions
	_, err = s.db.ExecContext(ctx, `
		UPDATE vpn_sessions
		SET is_active=0
		WHERE expires_at < ? AND is_active=1
	`, now)
	if err != nil {
		return nil, fmt.Errorf("cleanup sessions: %w", err)
	}

	// Delete expired tokens
	_, err = s.db.ExecContext(ctx, `
		DELETE FROM tokens WHERE expires_at < ?
	`, now)
	if err != nil {
		return nil, fmt.Errorf("cleanup tokens: %w", err)
	}

	return expiredKeys, nil
}

// GetAllActiveSessions returns all active sessions
func (s *AuthStoreV2) GetAllActiveSessions() ([]*VPNSession, error) {
	ctx := context.Background()

	rows, err := s.db.QueryContext(ctx, `
		SELECT id, user_id, session_id, device_name, device_id,
		       client_public_key, client_private_key, assigned_ip,
		       created_at, expires_at, last_handshake, is_active
		FROM vpn_sessions
		WHERE is_active=1
	`)
	if err != nil {
		return nil, fmt.Errorf("query sessions: %w", err)
	}
	defer rows.Close()

	var sessions []*VPNSession
	for rows.Next() {
		var session VPNSession
		var createdAtUnix, expiresAtUnix int64
		var lastHandshakeUnix sql.NullInt64

		err := rows.Scan(
			&session.ID, &session.UserID, &session.SessionID,
			&session.DeviceName, &session.DeviceID,
			&session.ClientPublicKey, &session.ClientPrivateKey, &session.AssignedIP,
			&createdAtUnix, &expiresAtUnix, &lastHandshakeUnix, &session.IsActive,
		)
		if err != nil {
			log.Printf("Warning: failed to scan session: %v", err)
			continue
		}

		session.CreatedAt = time.Unix(createdAtUnix, 0)
		session.ExpiresAt = time.Unix(expiresAtUnix, 0)
		if lastHandshakeUnix.Valid {
			t := time.Unix(lastHandshakeUnix.Int64, 0)
			session.LastHandshake = &t
		}

		sessions = append(sessions, &session)
	}

	return sessions, nil
}

// ClientSettings holds per-user threat protection preferences
type ClientSettings struct {
	UserID           int64 `json:"user_id"`
	ThreatProtection bool  `json:"threat_protection"`
	AdBlock          bool  `json:"ad_block"`
	MalwareBlock     bool  `json:"malware_block"`
	TrackerBlock     bool  `json:"tracker_block"`
}

// GetClientSettings retrieves protection settings for a user, returning defaults if none saved
func (s *AuthStoreV2) GetClientSettings(userID int64) (*ClientSettings, error) {
	ctx := context.Background()

	var cs ClientSettings
	cs.UserID = userID

	err := s.db.QueryRowContext(ctx, `
		SELECT threat_protection, ad_block, malware_block, tracker_block
		FROM client_settings WHERE user_id=?
	`, userID).Scan(&cs.ThreatProtection, &cs.AdBlock, &cs.MalwareBlock, &cs.TrackerBlock)

	if errors.Is(err, sql.ErrNoRows) {
		// Return defaults (all enabled)
		cs.ThreatProtection = true
		cs.AdBlock = true
		cs.MalwareBlock = true
		cs.TrackerBlock = true
		return &cs, nil
	}
	if err != nil {
		return nil, fmt.Errorf("query client settings: %w", err)
	}

	return &cs, nil
}

// SaveClientSettings upserts protection settings for a user
func (s *AuthStoreV2) SaveClientSettings(cs *ClientSettings) error {
	ctx := context.Background()

	_, err := s.db.ExecContext(ctx, `
		INSERT INTO client_settings (user_id, threat_protection, ad_block, malware_block, tracker_block, updated_at)
		VALUES (?, ?, ?, ?, ?, ?)
		ON CONFLICT(user_id) DO UPDATE SET
			threat_protection=excluded.threat_protection,
			ad_block=excluded.ad_block,
			malware_block=excluded.malware_block,
			tracker_block=excluded.tracker_block,
			updated_at=excluded.updated_at
	`, cs.UserID, cs.ThreatProtection, cs.AdBlock, cs.MalwareBlock, cs.TrackerBlock, time.Now().Unix())

	if err != nil {
		return fmt.Errorf("save client settings: %w", err)
	}
	return nil
}

// UserListRecord represents a summarized VPN client for dashboard views
type UserListRecord struct {
	ID             int64     `json:"id"`
	Username       string    `json:"username"`
	Plan           string    `json:"plan"`
	CreatedAt      time.Time `json:"created_at"`
	ActiveSessions int       `json:"active_sessions"`
	TotalRxBytes   int64     `json:"total_rx_bytes"`
	TotalTxBytes   int64     `json:"total_tx_bytes"`
}

// GetAllUsers returns all registered users in the database
func (s *AuthStoreV2) GetAllUsers() ([]*UserListRecord, error) {
	ctx := context.Background()
	rows, err := s.db.QueryContext(ctx, `
		SELECT id, username, COALESCE(plan, 'Pro'), created_at FROM users ORDER BY created_at DESC
	`)
	if err != nil {
		return nil, fmt.Errorf("query users: %w", err)
	}
	defer rows.Close()

	var list []*UserListRecord
	for rows.Next() {
		var u UserListRecord
		var createdAtUnix int64
		if err := rows.Scan(&u.ID, &u.Username, &u.Plan, &createdAtUnix); err != nil {
			return nil, fmt.Errorf("scan user: %w", err)
		}
		u.CreatedAt = time.Unix(createdAtUnix, 0)
		list = append(list, &u)
	}
	return list, nil
}

// ChangeUserPassword changes a client's password by rehashing it
func (s *AuthStoreV2) ChangeUserPassword(userID int64, newPassword string) error {
	hash, err := bcrypt.GenerateFromPassword([]byte(newPassword), bcrypt.DefaultCost)
	if err != nil {
		return fmt.Errorf("hash password: %w", err)
	}
	ctx := context.Background()
	_, err = s.db.ExecContext(ctx, "UPDATE users SET password_hash=? WHERE id=?", string(hash), userID)
	if err != nil {
		return fmt.Errorf("update password: %w", err)
	}
	return nil
}

// UpdateUserPlan updates a user's subscription plan tier
func (s *AuthStoreV2) UpdateUserPlan(userID int64, newPlan string) error {
	ctx := context.Background()
	_, err := s.db.ExecContext(ctx, "UPDATE users SET plan=? WHERE id=?", newPlan, userID)
	if err != nil {
		return fmt.Errorf("update plan: %w", err)
	}
	return nil
}

// DeleteUser deletes a client, terminates all active sessions, and returns client public keys for WireGuard removal
func (s *AuthStoreV2) DeleteUser(userID int64) ([]string, error) {
	s.mu.Lock()
	defer s.mu.Unlock()

	ctx := context.Background()
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, fmt.Errorf("begin transaction: %w", err)
	}
	defer func() { _ = tx.Rollback() }()

	// Fetch active session public keys first
	rows, err := tx.QueryContext(ctx, "SELECT client_public_key FROM vpn_sessions WHERE user_id=? AND is_active=1", userID)
	var pubKeys []string
	if err == nil {
		for rows.Next() {
			var pk string
			if err := rows.Scan(&pk); err == nil {
				pubKeys = append(pubKeys, pk)
			}
		}
		rows.Close()
	}

	// Terminate active sessions in db
	_, _ = tx.ExecContext(ctx, "UPDATE vpn_sessions SET is_active=0 WHERE user_id=?", userID)

	// Clean up related DB records
	_, _ = tx.ExecContext(ctx, "DELETE FROM tokens WHERE user_id=?", userID)
	_, _ = tx.ExecContext(ctx, "DELETE FROM client_settings WHERE user_id=?", userID)
	_, err = tx.ExecContext(ctx, "DELETE FROM users WHERE id=?", userID)
	if err != nil {
		return nil, fmt.Errorf("delete user row: %w", err)
	}

	if err := tx.Commit(); err != nil {
		return nil, fmt.Errorf("commit delete: %w", err)
	}

	return pubKeys, nil
}
