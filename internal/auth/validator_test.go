package auth

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/base64"
	"encoding/pem"
	"testing"
	"time"

	jwtmiddlewarevalidator "github.com/auth0/go-jwt-middleware/v3/validator"
	"github.com/golang-jwt/jwt/v5"
)

func generateTestRSAKeypair(t *testing.T) (*rsa.PrivateKey, string) {
	t.Helper()

	privKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("rsa.GenerateKey() error = %v", err)
	}

	derBytes, err := x509.MarshalPKIXPublicKey(&privKey.PublicKey)
	if err != nil {
		t.Fatalf("x509.MarshalPKIXPublicKey() error = %v", err)
	}

	pemBytes := pem.EncodeToMemory(&pem.Block{
		Type:  "PUBLIC KEY",
		Bytes: derBytes,
	})
	return privKey, base64.StdEncoding.EncodeToString(pemBytes)
}

func signTestToken(t *testing.T, privKey *rsa.PrivateKey, issuer, audience, sub string, exp time.Time) string {
	t.Helper()

	claims := jwt.MapClaims{
		"iss":                              issuer,
		"aud":                              []string{audience},
		"sub":                              sub,
		"iat":                              time.Now().Add(-5 * time.Minute).Unix(),
		"exp":                              exp.Unix(),
		"https://api.nusagizi.com/email":   "loadtest.mother.0001@nusagizi.test",
		"https://api.nusagizi.com/username": "loadtest_mother_01",
	}
	token := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
	token.Header["kid"] = "loadtest-key-1"

	signed, err := token.SignedString(privKey)
	if err != nil {
		t.Fatalf("SignedString() error = %v", err)
	}
	return signed
}

func TestNewValidatorWithPublicKeyB64_ValidToken(t *testing.T) {
	privKey, pubKeyB64 := generateTestRSAKeypair(t)
	domain := "staging.example.auth0.com"
	audience := "https://staging.api.nusagizi.com"

	v, err := NewValidatorWithPublicKeyB64(domain, audience, pubKeyB64)
	if err != nil {
		t.Fatalf("NewValidatorWithPublicKeyB64() error = %v", err)
	}

	rawToken := signTestToken(t, privKey, "https://"+domain+"/", audience, "auth0|loadtest-mother-01", time.Now().Add(time.Hour))
	claimsAny, err := v.ValidateToken(context.Background(), rawToken)
	if err != nil {
		t.Fatalf("ValidateToken() error = %v", err)
	}

	validated, ok := claimsAny.(*jwtmiddlewarevalidator.ValidatedClaims)
	if !ok {
		t.Fatalf("claims type = %T, want *validator.ValidatedClaims", claimsAny)
	}
	if validated.RegisteredClaims.Subject != "auth0|loadtest-mother-01" {
		t.Fatalf("sub = %q, want %q", validated.RegisteredClaims.Subject, "auth0|loadtest-mother-01")
	}

	custom, ok := validated.CustomClaims.(*CustomClaims)
	if !ok {
		t.Fatalf("CustomClaims type = %T, want *CustomClaims", validated.CustomClaims)
	}
	if custom.Email != "loadtest.mother.0001@nusagizi.test" || custom.Username != "loadtest_mother_01" {
		t.Fatalf("custom claims = %+v", custom)
	}
}

func TestNewValidatorWithPublicKeyB64_RejectsWrongKeyAndExpiredToken(t *testing.T) {
	privKey, pubKeyB64 := generateTestRSAKeypair(t)
	otherPrivKey, _ := generateTestRSAKeypair(t)
	domain := "staging.example.auth0.com"
	audience := "https://staging.api.nusagizi.com"

	v, err := NewValidatorWithPublicKeyB64(domain, audience, pubKeyB64)
	if err != nil {
		t.Fatalf("NewValidatorWithPublicKeyB64() error = %v", err)
	}

	wrongKeyToken := signTestToken(t, otherPrivKey, "https://"+domain+"/", audience, "auth0|loadtest-mother-01", time.Now().Add(time.Hour))
	if _, err := v.ValidateToken(context.Background(), wrongKeyToken); err == nil {
		t.Fatal("ValidateToken() succeeded with wrong signing key, want error")
	}

	expiredToken := signTestToken(t, privKey, "https://"+domain+"/", audience, "auth0|loadtest-mother-01", time.Now().Add(-5*time.Minute))
	if _, err := v.ValidateToken(context.Background(), expiredToken); err == nil {
		t.Fatal("ValidateToken() succeeded with expired token, want error")
	}
}

func TestParseRSAPublicKeyB64_InvalidInputs(t *testing.T) {
	if _, err := ParseRSAPublicKeyB64("not-base64!!!"); err == nil {
		t.Fatal("expected error for invalid base64")
	}
	if _, err := ParseRSAPublicKeyB64(base64.StdEncoding.EncodeToString([]byte("not-pem"))); err == nil {
		t.Fatal("expected error for invalid PEM")
	}
	if _, err := NewValidatorWithPublicKeyB64("", "aud", "dGVzdA=="); err == nil {
		t.Fatal("expected error for empty domain")
	}
}
