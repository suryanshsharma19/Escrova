# Deployment Guide

Target: one Linux VM running Docker Compose, with Nginx providing HTTPS. (An alternative using managed platforms is in section 9.)

> Verify current prices and free-tier limits of any hosting provider before choosing; they change often.

## 1. Requirements
- Linux VM (Ubuntu LTS recommended), **2 vCPU and 4 GB RAM** minimum for five JVMs plus PostgreSQL and RabbitMQ (2 GB only works with tight `-Xmx` settings and fewer services).
- A domain name pointing to the VM's public IP (A record).
- Ports 80 and 443 open; **everything else closed** (SSH restricted to your IP if possible).
- Razorpay **test** keys.

## 2. Prepare the Server
```bash
# Update and install Docker (follow Docker's official instructions for your distro)
sudo apt update && sudo apt upgrade -y
sudo apt install -y ca-certificates curl git ufw
# ... install Docker Engine + Compose plugin ...

# Firewall
sudo ufw allow OpenSSH
sudo ufw allow 80,443/tcp
sudo ufw enable

# Optional: non-root user for deployments
sudo adduser deploy && sudo usermod -aG docker deploy
```

## 3. Get the Application
```bash
sudo -iu deploy
git clone https://github.com/<your-org>/escrowhire.git
cd escrowhire
cp .env.example .env
nano .env        # production values; never reuse dev secrets
```
Production `.env` checklist:
- [ ] New random `JWT_SECRET` (48+ chars)
- [ ] Strong, unique DB and RabbitMQ passwords
- [ ] Razorpay **test** keys and the webhook secret
- [ ] `FRONTEND_ORIGIN=https://<your-domain>`
- [ ] Spring profile `prod` (no seed data, Swagger disabled or protected)
- [ ] File permissions: `chmod 600 .env`

## 4. Production Compose Notes
`docker-compose.yml` (production) should:
- Publish **only Nginx** (80/443). Gateway, services, PostgreSQL and RabbitMQ stay on the internal network.
- Use named volumes for PostgreSQL and RabbitMQ.
- Define `restart: unless-stopped` and health checks, with `depends_on: condition: service_healthy`.
- Set memory-friendly JVM flags: `JAVA_OPTS=-Xms128m -Xmx256m`.
- Not expose the RabbitMQ management UI publicly.

## 5. HTTPS with Nginx and Let's Encrypt
1. Start Nginx on port 80 first and serve the ACME challenge path.
2. Obtain a certificate (Certbot, webroot or standalone):
   ```bash
   sudo certbot certonly --webroot -w /var/www/certbot -d <your-domain>
   ```
3. Configure Nginx (essentials):
   ```nginx
   server {
     listen 80;
     server_name <your-domain>;
     location /.well-known/acme-challenge/ { root /var/www/certbot; }
     location / { return 301 https://$host$request_uri; }
   }

   server {
     listen 443 ssl http2;
     server_name <your-domain>;
     ssl_certificate     /etc/letsencrypt/live/<your-domain>/fullchain.pem;
     ssl_certificate_key /etc/letsencrypt/live/<your-domain>/privkey.pem;

     # React build
     root /usr/share/nginx/html;
     location / { try_files $uri /index.html; }

     # REST API
     location /api/ {
       proxy_pass http://api-gateway:8080;
       proxy_set_header Host $host;
       proxy_set_header X-Real-IP $remote_addr;
       proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
       proxy_set_header X-Forwarded-Proto $scheme;
       client_max_body_size 5m;
     }

     # WebSocket (chat). The upgrade headers are mandatory.
     location /ws {
       proxy_pass http://chat-service:8084;
       proxy_http_version 1.1;
       proxy_set_header Upgrade $http_upgrade;
       proxy_set_header Connection "upgrade";
       proxy_set_header Host $host;
       proxy_read_timeout 3600s;
     }
   }
   ```
4. Renew automatically (`certbot renew` via cron or systemd timer) and reload Nginx.

## 6. Deploy
```bash
docker compose pull          # or: docker compose build
docker compose up -d
docker compose ps            # all services should be "healthy"
docker compose logs -f payment-service
```

## 7. Post-Deployment Checks
| Check | How |
|---|---|
| Health | `curl -s https://<domain>/api/v1/actuator/health` (or the exposed health route) returns `UP` |
| Frontend loads | Browser at `https://<domain>` |
| Login works | Use the seeded or newly registered accounts |
| Webhook configured | Razorpay dashboard (test) → webhook URL `https://<domain>/api/v1/webhooks/razorpay`; send a test event and confirm `200` in logs |
| Funding end to end | Make a test payment; contract becomes ACTIVE |
| WebSocket | Chat between two browsers works over HTTPS (`wss`) |
| RabbitMQ | Queues empty, DLQs empty (via SSH tunnel to the management UI) |
| Ledger reconciliation | Admin ledger endpoint returns total `0` |

## 8. Operations

### 8.1 CI/CD (GitHub Actions)
`deploy.yml` (on tag or merge to `main`):
1. Build and test, then push images to the registry.
2. SSH to the VM (`appleboy/ssh-action` or `ssh` with a deploy key stored in GitHub Secrets).
3. `docker compose pull && docker compose up -d`.
4. Smoke test; fail the workflow if health checks fail.

### 8.2 Backups
```bash
# nightly cron on the VM
docker exec postgres pg_dumpall -U postgres | gzip > /backups/pg_$(date +%F).sql.gz
```
Keep at least 7 days, copy off the VM, and **test a restore** once before demo day.

### 8.3 Logs and Monitoring
- `docker compose logs --tail=200 -f <service>`
- Logs carry a `traceId` per request, so grep for it across services.
- Optional: Prometheus plus Grafana for metrics.

### 8.4 Rollback
Tag images by version (`:v0.3`); to roll back, set the previous tag in the compose file and run `docker compose up -d`. Database migrations are forward-only; write a corrective migration rather than editing an old one.

### 8.5 Updating Dependencies
Apply security updates in a branch, run the full test suite, then deploy.

## 9. Alternative: Managed Platforms
| Part | Option |
|---|---|
| Frontend | Vercel or Netlify (set the API base URL) |
| Backend services | Render, Railway or Fly.io (one container per service) |
| PostgreSQL | The platform's managed Postgres, or Neon/Supabase |
| RabbitMQ | CloudAMQP free plan, or run it as a container |

Cautions: free tiers often **sleep idle services**, making the first request slow and potentially delaying webhooks; WebSockets and cron-style jobs may have restrictions. Check each provider's current limits. For a demo, a single VM is usually more predictable.

## 10. Security Hardening Checklist
- [ ] Only ports 80/443 (and restricted SSH) are reachable
- [ ] SSH key login only; password login disabled
- [ ] Strong unique secrets; `.env` is `chmod 600` and not in Git
- [ ] Services run as non-root containers
- [ ] Swagger UI disabled or protected in production
- [ ] Rate limits on login and the webhook endpoint
- [ ] HTTPS enforced; HSTS enabled
- [ ] Razorpay webhook secret set and verified in code
- [ ] Automatic OS security updates enabled
- [ ] Backups tested

## 11. Demo-Day Checklist
- [ ] Fresh seeded data and known demo accounts
- [ ] Razorpay test card/UPI details written down
- [ ] Tunnel or domain verified; webhook delivering
- [ ] Backup taken; recorded demo video ready as a fallback
- [ ] Two browsers/profiles prepared (client, freelancer) plus admin
