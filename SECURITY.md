# Security Policy

## Supported Versions

We actively support the following versions with security updates:

| Version | Supported          |
| ------- | ------------------ |
| 1.x.x   | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, please report them via email to the repository owner or through GitHub's private vulnerability reporting feature.

### What to Include

Please include the following information:

1. **Type of vulnerability** (e.g., SQL injection, XSS, authentication bypass)
2. **Location** (file path, line number, affected component)
3. **Step-by-step reproduction** instructions
4. **Potential impact** of the vulnerability
5. **Suggested fix** (if available)

### Response Timeline

- **Initial Response**: Within 48 hours
- **Status Update**: Within 7 days
- **Fix Timeline**: Critical vulnerabilities within 30 days, others within 90 days

## Security Best Practices for Deployment

### Required Before Production

1. **Change all default secrets** in `.env.production`:
   ```bash
   # Generate strong passwords
   openssl rand -base64 32  # For POSTGRES_PASSWORD
   openssl rand -base64 48  # For JWT_SECRET
   ```

2. **Enable HTTPS** - Never run in production without TLS:
   - Use Let's Encrypt certificates via Caddy
   - Configure your domain in `Caddyfile`
   - Or use a reverse proxy/load balancer with TLS termination

3. **Review environment variables** - Ensure no secrets are committed:
   ```bash
   # Check for committed secrets
   git log --all --full-history --source --pretty=format:"%H" -- .env
   ```

4. **Enable firewall rules**:
   - Only expose ports 80 (HTTP) and 443 (HTTPS)
   - Block direct access to ports 5001 (backend), 3000 (frontend), 5432 (PostgreSQL)

5. **Set up automated backups**:
   ```bash
   # Backup PostgreSQL database
   docker-compose exec postgres pg_dump -U spectra spectra_platform > backup-$(date +%F).sql
   ```

### Ongoing Security Practices

1. **Rotate secrets regularly** (every 90 days minimum):
   - JWT_SECRET
   - POSTGRES_PASSWORD
   - API keys for integrations

2. **Monitor logs** for suspicious activity:
   ```bash
   docker-compose logs -f backend | grep -i "error\|unauthorized\|failed"
   ```

3. **Keep dependencies updated**:
   ```bash
   # Backend
   cd platform/backend && npm audit fix

   # Frontend
   cd platform/frontend && npm audit fix

   # Python scanner
   pip list --outdated
   ```

4. **Regular security scans**:
   - Use the built-in vulnerability scanner
   - Run `npm audit` and `pip-audit` regularly
   - Monitor GitHub Security Advisories

### Network Security

- **Docker network isolation**: Services communicate via internal network only
- **Database**: Not exposed to host, only accessible via backend
- **Backend API**: Proxied through Caddy, rate-limited
- **CORS**: Configured to accept requests only from frontend domain

### Authentication Security

- **JWT tokens**: 24-hour expiration (configurable via `JWT_EXPIRES_IN`)
- **Password hashing**: bcryptjs with salt rounds
- **Session management**: Stateless JWT-based authentication
- **Rate limiting**: 100 requests/minute per IP (configurable)

### Known Security Considerations

1. **AI Analysis (Optional)**: Ollama integration is disabled by default. If enabled, ensure it's not exposed to public internet.
2. **Scanner API**: The Python scanner API should be internal-only or protected with API keys.
3. **Database Migrations**: Always backup before running migrations in production.

## Security Features

### Built-in Protections

- **SQL Injection**: Prevented via Prisma ORM parameterized queries
- **XSS**: React's built-in XSS protection + Content Security Policy headers
- **CSRF**: Token-based protection for state-changing operations
- **Clickjacking**: X-Frame-Options header set to DENY
- **HTTPS**: Caddy automatic TLS via Let's Encrypt
- **Rate Limiting**: Express rate limiter on API routes

### Security Headers

Configured via Caddy:
```
X-Content-Type-Options: nosniff
X-Frame-Options: DENY
Referrer-Policy: strict-origin-when-cross-origin
Permissions-Policy: camera=(), microphone=(), geolocation=()
```

## Vulnerability Disclosure Policy

We follow responsible disclosure principles:

1. Vulnerabilities will be acknowledged within 48 hours
2. We will work with security researchers to understand and fix issues
3. Credit will be given to researchers who responsibly disclose vulnerabilities
4. Fixes will be released as soon as possible with appropriate severity levels

## Contact

For security concerns, contact the repository maintainers or open a security advisory on GitHub.
