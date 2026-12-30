# syntax=docker/dockerfile:1

# Multi-stage Dockerfile for Next.js standalone deployment on ARM64/Graviton
# Build with: docker build --platform linux/arm64 -t portfolio-app .

# --- Stage 1: Build the application ---
FROM --platform=linux/arm64 node:20-alpine AS builder
WORKDIR /app

ENV NEXT_TELEMETRY_DISABLED=1

# Build-time args for Next.js config (remotePatterns, etc.)
ARG S3_BUCKET_NAME=portfolio-assets
ARG AWS_REGION=us-east-1
ENV S3_BUCKET_NAME=${S3_BUCKET_NAME}
ENV AWS_REGION=${AWS_REGION}

# Install libc6-compat for Alpine compatibility with some npm packages
RUN apk add --no-cache libc6-compat

COPY package.json package-lock.json ./
RUN npm ci

COPY . .
RUN npm run build

# --- Stage 2: Production runner ---
FROM --platform=linux/arm64 node:20-alpine AS runner
WORKDIR /app

# Lets the same image run on AWS Lambda. Ignored everywhere else (ECS, local).
COPY --from=public.ecr.aws/awsguru/aws-lambda-adapter:1.1.0 /lambda-adapter /opt/extensions/lambda-adapter

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

# Create non-root user for security
RUN addgroup --system --gid 1001 nodejs && \
    adduser --system --uid 1001 nextjs

# Copy public assets
COPY --from=builder /app/public ./public

# Set correct permissions for prerender cache
RUN mkdir .next && chown nextjs:nodejs .next

# Copy standalone output (includes server.js and required node_modules)
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

# Lambda can only write to /tmp, so the runtime image cache lives there
RUN rm -rf .next/cache && ln -s /tmp/next-cache .next/cache

USER nextjs

EXPOSE 3000

ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["sh", "-c", "mkdir -p /tmp/next-cache && exec node server.js"]
