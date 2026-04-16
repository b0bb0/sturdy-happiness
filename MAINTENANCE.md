# Production Maintenance Guide

This guide covers ongoing maintenance tasks for SpectraPRO in production.

## Automated Maintenance with Cron

### Set Up Automated Tasks

Create a cron configuration file:

```bash
sudo nano /etc/cron.d/spectrapro
```

Add the following cron jobs (adjust paths to match your installation):

```bash
# SpectraPRO Automated Maintenance
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin

# Health check every 5 minutes
*/5 * * * * root /home/spectrapro/scripts/health-check.sh >> /var/log/spectrapro-health.log 2>&1

# Daily backup at 2 AM (retain 7 days)
0 2 * * * root /home/spectrapro/scripts/backup.sh 7 >> /var/log/spectrapro-backup.log 2>&1

# Weekly log cleanup (every Sunday at 3 AM)
0 3 * * 0 root find /var/log/spectrapro-*.log -mtime +30 -delete

# Monthly dependency check (first day of month at 4 AM)
0 4 1 * * root cd /home/spectrapro/platform/backend && npm audit >> /var/log/spectrapro-audit.log 2>&1

# Restart containers weekly (every Monday at 4 AM for minimal downtime)
0 4 * * 1 root cd /home/spectrapro && docker-compose restart
```

### Verify Cron Setup

```bash
# Check cron job syntax
sudo crontab -l

# Verify log files are created
ls -lh /var/log/spectrapro-*.log

# Test backup script manually
sudo /home/spectrapro/scripts/backup.sh

# Test health check manually
sudo /home/spectrapro/scripts/health-check.sh
```

## Manual Maintenance Tasks

### Daily Tasks (5 minutes)

1. **Check logs for errors**:
   ```bash
   docker-compose logs --tail=100 backend | grep -i error
   docker-compose logs --tail=100 frontend | grep -i error
   ```

2. **Verify services are running**:
   ```bash
   docker-compose ps
   ./scripts/health-check.sh
   ```

3. **Check disk space**:
   ```bash
   df -h
   docker system df
   ```

### Weekly Tasks (15 minutes)

1. **Review security logs**:
   ```bash
   # Check for failed login attempts
   docker-compose logs backend | grep -i "unauthorized\|failed\|forbidden"

   # Check for unusual activity patterns
   docker-compose logs backend | grep -i "rate limit"
   ```

2. **Verify backups**:
   ```bash
   ls -lh backups/
   # Test restore on non-production system
   ```

3. **Update dependencies** (if security updates available):
   ```bash
   cd platform/backend
   npm audit
   npm audit fix  # Only non-breaking changes

   cd ../frontend
   npm audit
   npm audit fix
   ```

4. **Check container resource usage**:
   ```bash
   docker stats --no-stream
   ```

### Monthly Tasks (30 minutes)

1. **Review access logs**:
   ```bash
   # Check Caddy access logs for anomalies
   docker-compose logs caddy | tail -1000
   ```

2. **Database maintenance**:
   ```bash
   # Check database size
   docker-compose exec postgres psql -U spectra -d spectra_platform -c "\l+"

   # Vacuum database (reclaim space)
   docker-compose exec postgres psql -U spectra -d spectra_platform -c "VACUUM ANALYZE;"
   ```

3. **Security audit**:
   ```bash
   # Check for outdated dependencies
   cd platform/backend && npm audit

   # Check Docker image vulnerabilities
   docker scan spectrapro-backend

   # Review SECURITY.md for updates
   ```

4. **Performance review**:
   ```bash
   # Review response times
   curl -w "@curl-format.txt" -o /dev/null -s http://localhost/api/health

   # Check slow queries in logs
   docker-compose logs backend | grep -i "slow query"
   ```

### Quarterly Tasks (1-2 hours)

1. **Full security assessment**:
   - Review all authentication mechanisms
   - Check for exposed ports: `nmap localhost`
   - Verify firewall rules
   - Test disaster recovery procedure

2. **Capacity planning**:
   - Analyze growth trends
   - Review disk space projections
   - Check database size growth
   - Plan for scaling if needed

3. **Documentation update**:
   - Update deployment documentation
   - Review and update runbooks
   - Document any configuration changes
   - Update team contact information

4. **Disaster recovery drill**:
   ```bash
   # Test full backup and restore
   ./scripts/backup.sh

   # On test system, restore and verify
   gunzip -c backups/postgres_*.sql.gz | docker-compose exec -T postgres psql -U spectra spectra_platform
   ```

## Emergency Procedures

### Service Down

```bash
# Check status
docker-compose ps

# View recent logs
docker-compose logs --tail=50

# Restart specific service
docker-compose restart backend

# Full restart if needed
docker-compose down && docker-compose up -d

# Check health
./scripts/health-check.sh
```

### High Resource Usage

```bash
# Identify resource-heavy containers
docker stats

# Check disk space
df -h
du -sh /var/lib/docker

# Clean up unused images/volumes
docker system prune -a

# Check for memory leaks
docker-compose logs backend | grep -i "memory\|heap"
```

### Database Issues

```bash
# Check database connections
docker-compose exec postgres psql -U spectra -d spectra_platform -c "SELECT count(*) FROM pg_stat_activity;"

# Check database locks
docker-compose exec postgres psql -U spectra -d spectra_platform -c "SELECT * FROM pg_locks WHERE NOT granted;"

# Restart database (last resort)
docker-compose restart postgres
```

### Security Incident

1. **Isolate the system** (if compromised):
   ```bash
   docker-compose down
   ```

2. **Capture evidence**:
   ```bash
   docker-compose logs > incident-logs-$(date +%F).txt
   cp -r backups/ incident-backups-$(date +%F)/
   ```

3. **Review access logs** for suspicious activity

4. **Rotate all secrets** after incident resolution:
   ```bash
   # Generate new secrets
   openssl rand -base64 48

   # Update .env
   nano .env

   # Restart services
   docker-compose restart
   ```

5. **Follow SECURITY.md** vulnerability reporting process

## Monitoring & Alerts

### Set Up Monitoring (Optional but Recommended)

Consider implementing:

1. **Uptime monitoring**: UptimeRobot, Pingdom, or similar
2. **Log aggregation**: ELK stack, Loki, or similar
3. **Metrics**: Prometheus + Grafana
4. **APM**: New Relic, Datadog, or similar

### Basic Email Alerts

Add to health-check script:

```bash
# In scripts/health-check.sh, add email notification
if [ $CHECKS_FAILED -gt 0 ]; then
    echo "Health check failed" | mail -s "SpectraPRO Alert" admin@example.com
fi
```

## Performance Optimization

### Database Optimization

```bash
# Create indexes for slow queries
docker-compose exec postgres psql -U spectra -d spectra_platform

# Analyze query performance
EXPLAIN ANALYZE SELECT * FROM vulnerabilities WHERE severity = 'critical';

# Update statistics
ANALYZE;
```

### Container Resource Limits

Edit `docker-compose.yml` to add resource limits:

```yaml
services:
  backend:
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G
```

### Caching Strategy

1. Enable Redis for session caching (optional)
2. Configure CDN for static assets
3. Enable browser caching via Caddy headers

## Compliance & Audit

### Audit Log Review

```bash
# Export audit logs monthly
docker-compose exec postgres psql -U spectra -d spectra_platform -c "COPY (SELECT * FROM audit_logs WHERE created_at > NOW() - INTERVAL '30 days') TO STDOUT WITH CSV HEADER" > audit-$(date +%Y-%m).csv
```

### Data Retention

Implement data retention policies:

```bash
# Delete old scan data (adjust retention period as needed)
docker-compose exec postgres psql -U spectra -d spectra_platform -c "DELETE FROM scans WHERE created_at < NOW() - INTERVAL '1 year';"
```

### Backup Verification

```bash
# Monthly backup test on separate system
./scripts/backup.sh

# Verify backup integrity
gunzip -t backups/postgres_*.sql.gz
tar -tzf backups/config_*.tar.gz
```

## Scaling Considerations

### Horizontal Scaling

For high-traffic deployments:

1. **Load balancer**: Add Nginx/HAProxy in front of multiple backend instances
2. **Database replication**: Set up PostgreSQL read replicas
3. **Session storage**: Move to Redis for shared sessions
4. **File storage**: Move to S3/MinIO for scan results

### Vertical Scaling

Increase resources:

```bash
# Update docker-compose.yml resource limits
# Restart with new configuration
docker-compose up -d
```

## Troubleshooting

### Common Issues

| Issue | Solution |
|-------|----------|
| Port already in use | `docker-compose down && docker system prune` |
| Database connection fails | Check `.env` credentials, restart postgres container |
| Frontend won't load | Check `NEXT_PUBLIC_API_URL` in `.env` |
| Slow queries | Run `VACUUM ANALYZE` on database |
| Disk space full | Clean up old backups, run `docker system prune -a` |

### Debug Mode

Enable verbose logging:

```bash
# In .env
LOG_LEVEL=debug

# Restart services
docker-compose restart
```

## Support Resources

- **Documentation**: Review [DEPLOY.md](./DEPLOY.md), [SECURITY.md](./SECURITY.md)
- **Logs**: `docker-compose logs -f`
- **Health Check**: `./scripts/health-check.sh --verbose`
- **Database GUI**: `cd platform/backend && npm run prisma:studio`

---

**Remember**: Always test changes on a non-production system first!
