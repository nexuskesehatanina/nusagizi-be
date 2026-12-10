package auth

import (
	"context"
	"crypto/rsa"
	"crypto/x509"
	"encoding/base64"
	"encoding/pem"
	"fmt"
	"net/url"
	"strings"
	"time"

	"github.com/auth0/go-jwt-middleware/v3/jwks"
	"github.com/auth0/go-jwt-middleware/v3/validator"
)

// NewValidator builds an RS256 JWT validator backed by Auth0 JWKS discovery.
func NewValidator(domain, audience string) (*validator.Validator, error) {
	issuerURL, err := buildIssuerURL(domain)
	if err != nil {
		return nil, err
	}

	provider, err := jwks.NewCachingProvider(
		jwks.WithIssuerURL(issuerURL),
		jwks.WithCacheTTL(5*time.Minute),
	)
	if err != nil {
		return nil, fmt.Errorf("failed to create JWKS provider: %w", err)
	}

	return buildValidator(issuerURL.String(), audience, provider.KeyFunc)
}

// NewValidatorWithPublicKeyB64 builds an RS256 JWT validator using a local
// base64-encoded PEM RSA public key for staging load testing without Auth0 JWKS calls.
func NewValidatorWithPublicKeyB64(domain, audience, publicKeyB64 string) (*validator.Validator, error) {
	issuerURL, err := buildIssuerURL(domain)
	if err != nil {
		return nil, err
	}

	pubKey, err := ParseRSAPublicKeyB64(publicKeyB64)
	if err != nil {
		return nil, err
	}

	keyFunc := func(context.Context) (any, error) {
		return pubKey, nil
	}
	return buildValidator(issuerURL.String(), audience, keyFunc)
}

// ParseRSAPublicKeyB64 decodes a base64-encoded PEM RSA public key.
func ParseRSAPublicKeyB64(publicKeyB64 string) (*rsa.PublicKey, error) {
	pemBytes, err := base64.StdEncoding.DecodeString(strings.TrimSpace(publicKeyB64))
	if err != nil {
		return nil, fmt.Errorf("failed to decode base64 public key: %w", err)
	}

	block, _ := pem.Decode(pemBytes)
	if block == nil {
		return nil, fmt.Errorf("failed to decode PEM block from public key")
	}

	if block.Type == "RSA PUBLIC KEY" {
		pubKey, err := x509.ParsePKCS1PublicKey(block.Bytes)
		if err != nil {
			return nil, fmt.Errorf("failed to parse PKCS1 RSA public key: %w", err)
		}
		return pubKey, nil
	}

	parsed, err := x509.ParsePKIXPublicKey(block.Bytes)
	if err != nil {
		return nil, fmt.Errorf("failed to parse PKIX public key: %w", err)
	}

	pubKey, ok := parsed.(*rsa.PublicKey)
	if !ok {
		return nil, fmt.Errorf("public key is %T, expected *rsa.PublicKey", parsed)
	}
	return pubKey, nil
}

func buildIssuerURL(domain string) (*url.URL, error) {
	trimmed := strings.TrimSpace(domain)
	if trimmed == "" {
		return nil, fmt.Errorf("auth0 domain cannot be empty")
	}
	issuerURL, err := url.Parse("https://" + trimmed + "/")
	if err != nil {
		return nil, fmt.Errorf("failed to parse issuer URL: %w", err)
	}
	return issuerURL, nil
}

func buildValidator(issuer, audience string, keyFunc func(context.Context) (any, error)) (*validator.Validator, error) {
	jwtValidator, err := validator.New(
		validator.WithKeyFunc(keyFunc),
		validator.WithAlgorithm(validator.RS256),
		validator.WithIssuer(issuer),
		validator.WithAudience(audience),
		validator.WithCustomClaims(func() validator.CustomClaims {
			return &CustomClaims{}
		}),
		validator.WithAllowedClockSkew(30*time.Second),
	)
	if err != nil {
		return nil, fmt.Errorf("failed to create validator: %w", err)
	}
	return jwtValidator, nil
}
