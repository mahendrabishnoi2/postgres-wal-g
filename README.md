# PostgreSQL Alpine + WAL-G images

Multi-architecture Docker images based on the official PostgreSQL Alpine image,
with WAL-G compiled from source. The build includes Brotli, LZO, and libsodium
support and targets both `linux/amd64` and `linux/arm64`.

The GitHub Actions matrix currently builds PostgreSQL 14, 15, 16, 17, and 18
with WAL-G 3.0.8.

## Image tags

Every push to `main`, version tag, or manual workflow run publishes to GHCR:

```text
ghcr.io/<github-owner>/postgres-wal-g:postgres-18
ghcr.io/<github-owner>/postgres-wal-g:postgres-18-wal-g-3.0.8
ghcr.io/<github-owner>/postgres-wal-g:postgres-18-sha-<commit>
ghcr.io/<github-owner>/postgres-wal-g:latest
```

Replace `18` with any PostgreSQL version in the build matrix. `latest` points
to the newest PostgreSQL version in the matrix. A weekly scheduled build pulls
in patched official PostgreSQL and Alpine base images.

GitHub's automatically generated `GITHUB_TOKEN` is used for GHCR; no registry
secret is required. On the first publication, change the package visibility in
the repository or organization package settings if the image should be public.

## Build locally

```sh
docker build \
  --build-arg POSTGRES_VERSION=18 \
  --build-arg WAL_G_VERSION=3.0.8 \
  -t postgres-wal-g:local .

docker run --rm postgres-wal-g:local wal-g --version
docker run --rm postgres-wal-g:local postgres --version
```

## WAL-G configuration

Pass WAL-G configuration through container environment variables or mounted
secret files. For example, for an S3-compatible destination:

```yaml
services:
  postgres:
    image: ghcr.io/<github-owner>/postgres-wal-g:postgres-18
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
      WALG_S3_PREFIX: s3://postgres-backups/production
      AWS_REGION: ap-south-1
      AWS_SHARED_CREDENTIALS_FILE: /run/secrets/aws_credentials
    secrets:
      - postgres_password
      - aws_credentials
    volumes:
      - postgres-data:/var/lib/postgresql

secrets:
  postgres_password:
    file: ./secrets/postgres_password
  aws_credentials:
    file: ./secrets/aws_credentials

volumes:
  postgres-data:
```

The `aws_credentials` file uses the standard AWS credentials format. The
PostgreSQL 18 image stores versioned data beneath `/var/lib/postgresql`; for
PostgreSQL 17 and older, mount the volume at `/var/lib/postgresql/data`.

Configure PostgreSQL to archive WAL files with WAL-G:

```conf
archive_mode = on
archive_command = 'wal-g wal-push "%p"'
archive_timeout = 60
```

Then schedule base backups outside the database container, for example:

```sh
docker exec --user postgres <container-name> \
  sh -c 'wal-g backup-push "$PGDATA"'
```

Keep backups in remote object storage and regularly test restoration. Building
an image does not by itself configure backup retention or point-in-time recovery.

## Updating versions

Change `WAL_G_VERSION` and `WAL_G_COMMIT` in `.github/workflows/build.yml` and
the Dockerfile defaults together. The commit check prevents a moved upstream
tag from silently changing the build. Edit the workflow matrix to add or remove
PostgreSQL releases. The pull-request workflow builds an amd64 image without
publishing it; main and tag builds publish both supported architectures.
