package main

import (
	"context"
	"os"
	"path/filepath"
	"testing"
	"time"

	"nusagizi_be/internal/auth"
)

func TestBuildTestData_ValidatesWithAuthValidator(t *testing.T) {
	tmpDir := t.TempDir()
	opts := tokenOptions{
		Domain:     "staging.example.auth0.com",
		Audience:   "https://staging.api.nusagizi.com",
		OutPath:    filepath.Join(tmpDir, "test-tokens.json"),
		KeyOutPath: filepath.Join(tmpDir, "loadtest-private.pem"),
		B64OutPath: filepath.Join(tmpDir, "loadtest-public.b64"),
		TTL:        24 * time.Hour,
		Mothers:    2,
		Caregivers: 1,
	}

	if err := run(opts); err != nil {
		t.Fatalf("run() error = %v", err)
	}

	b64Bytes, err := os.ReadFile(opts.B64OutPath)
	if err != nil {
		t.Fatalf("read b64 output: %v", err)
	}

	validator, err := auth.NewValidatorWithPublicKeyB64(opts.Domain, opts.Audience, string(b64Bytes))
	if err != nil {
		t.Fatalf("NewValidatorWithPublicKeyB64() error = %v", err)
	}

	privKey, reused, err := loadOrCreatePrivateKey(opts.KeyOutPath, false)
	if err != nil || !reused {
		t.Fatalf("expected key reuse, reused=%v err=%v", reused, err)
	}

	data, err := buildTestData(privKey, opts, time.Now())
	if err != nil {
		t.Fatalf("buildTestData() error = %v", err)
	}
	if len(data.Mothers) != 2 || len(data.Caregivers) != 1 {
		t.Fatalf("unexpected counts: mothers=%d caregivers=%d", len(data.Mothers), len(data.Caregivers))
	}
	if data.Mothers[0].Children[0].Recipes[0] != "50000000-0000-4000-8000-00000000000a" {
		t.Fatalf("unexpected day-0 recipe ID: %s", data.Mothers[0].Children[0].Recipes[0])
	}

	if _, err := validator.ValidateToken(context.Background(), data.Mothers[0].Token); err != nil {
		t.Fatalf("generated mother token failed validator: %v", err)
	}
	if _, err := validator.ValidateToken(context.Background(), data.Caregivers[0].Token); err != nil {
		t.Fatalf("generated caregiver token failed validator: %v", err)
	}
}
