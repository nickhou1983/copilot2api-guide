# ---- Build Stage ----
FROM golang:1.23-alpine AS builder

RUN apk add --no-cache git ca-certificates

WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 go build -ldflags="-s -w" -o /copilot2api .

# ---- Runtime Stage ----
FROM alpine:3.20

RUN apk add --no-cache ca-certificates tzdata \
    && adduser -D -u 1000 appuser

COPY --from=builder /copilot2api /usr/local/bin/copilot2api

USER appuser

EXPOSE 7777

ENTRYPOINT ["copilot2api"]
CMD ["-host", "0.0.0.0", "-port", "7777"]
