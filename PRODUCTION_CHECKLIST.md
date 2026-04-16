# Production Deployment Checklist

Complete this checklist before deploying SpectraPRO to production.

## Pre-Deployment Security

### Secrets Management
- [ ] **Generate strong passwords** for all services:
  ```bash
  # PostgreSQL password (min 32 characters)
  openssl rand -base64 32

  # JWT secret (min 48 characters)
  openssl rand -base64 48
  ```

- [ ] **Update `.env` file** with generated secrets:
  ```bash
  cp .env.production .env
  nano .env  # Replace CHANGE_ME values
  ```

- [ ] **Verify no secrets committed** to git:
  ```bash
  git log --all --full-history -- .env .env.local
  # Should return nothing or only .env.production template
  ```

- [ ] **Validate `.gitignore`** includes:
  ```
  .env
  .env.local
  platform/backend/.env
  platform/frontend/.env.local
  ```

### TLS/HTTPS Configuration
- [ ] **Obtain domain name** or use server IP
- [ ] **Configure Caddyfile** with your domain:
  ```
  yourdomain.com {
    # Caddy auto-provisions Let's Encrypt
  ```

- [ ] **Test certificate provisioning** (if using domain):
  ```bash
  docker-compose logs caddy | grep -i certificate
  ```

- [ ] **Verify HTTPS redirect** works (HTTP → HTTPS)

### Network Security
- [ ] **Configure firewall** to allow only:
  - Port 80 (HTTP - for redirect)
  - Port 443 (HTTPS)
  - Port 22 (SSH - for server management)

- [ ] **Block direct access** to internal ports:
  - 5001 (Backend API)
  - 3000 (Frontend)
  - 5432 (PostgreSQL)
  - 5000 (Scanner API)

- [ ] **Verify Docker network isolation**:
  ```bash
  docker network inspect spectrapro_spectra
  # Should show internal network, not exposed ports
  ```

### Database Security
- [ ] **Strong PostgreSQL password** set (32+ characters)
- [ ] **Database not exposed** to host (no ports mapping in docker-compose.yml)
- [ ] **Initial backup** created:
  ```bash
  docker-compose exec postgres pg_dump -U spectra spectra_platform > initial-backup.sql
  ```

- [ ] **Test database restore** procedure:
  ```bash
  cat initial-backup.sql | docker-compose exec -T postgres psql -U spectra spectra_platform
  ```

## Infrastructure Setup

### Server Requirements
- [ ] **Minimum resources met**:
  - 4GB RAM (8GB recommended)
  - 2 CPU cores (4 recommended)
  - 20GB disk space (50GB recommended)
  - Ubuntu 20.04+ or similar Linux distribution

- [ ] **Docker installed** (20.10+):
  ```bash
  docker --version
  ```

- [ ] **Docker Compose installed** (2.0+):
  ```bash
  docker compose version
  ```

### Storage & Backups
- [ ] **Configure persistent volumes**:
  - postgres_data (database)
  - caddy_data (TLS certificates)
  - scanner_data (scan results)

- [ ] **Set up automated backups** (cron job):
  ```bash
  # Add to crontab: daily backups at 2 AM
  0 2 * * * /home/user/backup-spectrapro.sh
  ```

- [ ] **Test backup script**:
  ```bash
  ./backup-spectrapro.sh
  ls -lh backups/
  ```

- [ ] **Configure backup retention** (7 days minimum)

### Monitoring & Logging
- [ ] **Log rotation configured** in Caddy
- [ ] **Application logs accessible**:
  ```bash
  docker-compose logs -f --tail=100
  ```

- [ ] **Set up monitoring** (optional but recommended):
  - CPU/Memory usage
  - Disk space
  - Docker container health
  - Application response times

## Application Configuration

### Environment Variables
- [ ] **Review all variables** in `.env`:
  - POSTGRES_PASSWORD ✓
  - JWT_SECRET ✓
  - LOG_LEVEL (info for production)
  - JWT_EXPIRES_IN (24h recommended)
  - OLLAMA_* (if using AI features)

- [ ] **Frontend URLs** correctly set:
  - NEXT_PUBLIC_API_URL (your domain or IP)
  - NEXT_PUBLIC_APP_URL (your domain or IP)

### Database Migrations
- [ ] **Migrations applied**:
  ```bash
  docker-compose exec backend npx prisma migrate deploy
  ```

- [ ] **Verify migrations** succeeded:
  ```bash
  docker-compose exec backend npx prisma migrate status
  ```

- [ ] **Seed initial data** (optional):
  ```bash
  docker-compose exec backend npx prisma db seed
  ```

### Health Checks
- [ ] **Backend health endpoint** responds:
  ```bash
  curl http://localhost/api/health
  # Expected: {"status":"ok"}
  ```

- [ ] **Frontend loads**:
  ```bash
  curl -I http://localhost
  # Expected: HTTP 200 OK
  ```

- [ ] **Database connection** verified:
  ```bash
  docker-compose exec postgres psql -U spectra -d spectra_platform -c "\dt"
  ```

## Post-Deployment Validation

### Functional Testing
- [ ] **User registration** works
- [ ] **User login** works
- [ ] **Create test scan** completes successfully
- [ ] **Dashboard loads** with data
- [ ] **WebSocket connection** establishes (real-time updates)
- [ ] **Vulnerability view** displays correctly
- [ ] **Report generation** works (if applicable)

### Security Testing
- [ ] **HTTPS enforced** (HTTP redirects to HTTPS)
- [ ] **Security headers** present:
  ```bash
  curl -I https://yourdomain.com | grep -E "X-Frame|X-Content|Referrer"
  ```

- [ ] **Rate limiting** active:
  ```bash
  # Test with multiple rapid requests
  for i in {1..150}; do curl http://localhost/api/health; done
  # Should see 429 Too Many Requests after 100 requests
  ```

- [ ] **CORS policy** enforced (only frontend domain allowed)
- [ ] **JWT expiration** works correctly
- [ ] **SQL injection** protection verified (try via API)
- [ ] **XSS protection** verified (test in forms)

### Performance Validation
- [ ] **Response times** acceptable:
  - API: < 200ms for simple queries
  - Frontend: < 2s initial load
  - Database: < 100ms for indexed queries

- [ ] **Resource usage** within limits:
  ```bash
  docker stats --no-stream
  ```

- [ ] **No memory leaks** detected (monitor over 24h)

## Operational Readiness

### Documentation
- [ ] **Deployment notes** documented for team
- [ ] **Access credentials** securely stored (password manager)
- [ ] **Admin user** created and documented
- [ ] **Runbook** created for common operations

### Disaster Recovery
- [ ] **Backup restore** tested successfully
- [ ] **Rollback procedure** documented
- [ ] **Emergency contacts** list prepared
- [ ] **Incident response plan** in place

### Ongoing Maintenance
- [ ] **Update schedule** defined (weekly/monthly)
- [ ] **Security patch** procedure defined
- [ ] **Monitoring alerts** configured
- [ ] **Log review** schedule established (daily/weekly)

### Compliance & Legal
- [ ] **Data retention** policy defined
- [ ] **Privacy policy** in place (if applicable)
- [ ] **Terms of service** published (if applicable)
- [ ] **GDPR compliance** addressed (if EU users)
- [ ] **License** file included (verify LICENSE file exists)

## Launch Checklist

### Final Pre-Launch
- [ ] **All above items completed**
- [ ] **Team briefed** on deployment
- [ ] **Rollback plan** ready
- [ ] **Support schedule** arranged

### Launch
- [ ] **Start services**:
  ```bash
  docker-compose up -d
  ```

- [ ] **Verify all containers healthy**:
  ```bash
  docker-compose ps
  ```

- [ ] **Monitor logs** for first hour:
  ```bash
  docker-compose logs -f
  ```

### Post-Launch (First 24 Hours)
- [ ] **Monitor resource usage** continuously
- [ ] **Check for errors** in logs every 2 hours
- [ ] **User feedback** collected and addressed
- [ ] **Performance metrics** captured
- [ ] **First backup** completed and verified

## Maintenance Schedule

### Daily
- Review error logs
- Check disk space
- Verify backups completed

### Weekly
- Review security logs
- Check for dependency updates
- Performance review

### Monthly
- Rotate secrets (if policy requires)
- Security audit
- Disaster recovery drill
- Update dependencies

### Quarterly
- Full security assessment
- Capacity planning review
- Documentation update
- DR plan update

---

**Production Readiness Score**: Complete all items for 100% production-ready status.

**Need Help?** See [DEPLOY.md](./DEPLOY.md) for detailed deployment instructions.
