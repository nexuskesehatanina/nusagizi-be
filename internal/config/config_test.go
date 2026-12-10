package config

import (
	"strings"
	"testing"
)

func TestValidateLoadTestAuth(t *testing.T) {
	tests := []struct {
		name        string
		appEnv      string
		publicKey   string
		wantEnabled bool
		wantErrPart string
	}{
		{
			name:        "disabled when public key is empty in production",
			appEnv:      "production",
			publicKey:   "",
			wantEnabled: false,
		},
		{
			name:        "disabled when public key is empty in staging",
			appEnv:      "staging",
			publicKey:   "",
			wantEnabled: false,
		},
		{
			name:        "enabled in staging when public key is set",
			appEnv:      "staging",
			publicKey:   "dGVzdA==",
			wantEnabled: true,
		},
		{
			name:        "rejected in production when public key is set",
			appEnv:      "production",
			publicKey:   "dGVzdA==",
			wantEnabled: false,
			wantErrPart: "only allowed when APP_ENV=staging",
		},
		{
			name:        "rejected when APP_ENV is empty and public key is set",
			appEnv:      "",
			publicKey:   "dGVzdA==",
			wantEnabled: false,
			wantErrPart: "only allowed when APP_ENV=staging",
		},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			cfg := &Config{
				AppEnv:               tc.appEnv,
				LoadTestPublicKeyB64: tc.publicKey,
			}
			got, err := cfg.ValidateLoadTestAuth()
			if tc.wantErrPart != "" {
				if err == nil || !strings.Contains(err.Error(), tc.wantErrPart) {
					t.Fatalf("ValidateLoadTestAuth() error = %v, want substring %q", err, tc.wantErrPart)
				}
				if got {
					t.Fatalf("ValidateLoadTestAuth() got = true on error, want false")
				}
				return
			}
			if err != nil {
				t.Fatalf("ValidateLoadTestAuth() unexpected error = %v", err)
			}
			if got != tc.wantEnabled {
				t.Fatalf("ValidateLoadTestAuth() = %v, want %v", got, tc.wantEnabled)
			}
		})
	}
}
