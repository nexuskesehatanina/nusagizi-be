// Command gen-tokens generates an RSA 2048-bit keypair (reusing an existing
// private key by default), prints LOADTEST_PUBLIC_KEY_B64 for .env.staging, and
// writes RS256 test tokens aligned with load-tests/data/seed-loadtest.sql.
package main

import (
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const (
	defaultAudience   = "https://staging.api.nusagizi.com"
	defaultKeyID      = "loadtest-key-1"
	customClaimEmail  = "https://api.nusagizi.com/email"
	customClaimUser   = "https://api.nusagizi.com/username"
	clockSkewBackdate = 5 * time.Minute
)

type tokenOptions struct {
	Domain     string
	Audience   string
	OutPath    string
	KeyOutPath string
	B64OutPath string
	TTL        time.Duration
	Mothers    int
	Caregivers int
	RegenKey   bool
}

type childData struct {
	ID      string   `json:"id"`
	Recipes []string `json:"recipes"`
}

type accountData struct {
	Auth0ID  string      `json:"auth0_id"`
	Token    string      `json:"token"`
	Children []childData `json:"children"`
}

type testData struct {
	Mothers    []accountData `json:"mothers"`
	Caregivers []accountData `json:"caregivers"`
}

type userSpec struct {
	Auth0ID  string
	Email    string
	Username string
	Child    childData
}

func main() {
	opts := parseFlags()
	if err := run(opts); err != nil {
		fmt.Fprintf(os.Stderr, "error: %v\n", err)
		os.Exit(1)
	}
}

func parseFlags() tokenOptions {
	envDomain := strings.TrimSpace(os.Getenv("AUTH0_DOMAIN"))
	envAudience := strings.TrimSpace(os.Getenv("AUTH0_AUDIENCE"))
	if envAudience == "" {
		envAudience = defaultAudience
	}

	var opts tokenOptions
	flag.StringVar(&opts.Domain, "domain", envDomain, "Staging AUTH0_DOMAIN (tanpa https://), dipakai untuk klaim iss")
	flag.StringVar(&opts.Audience, "audience", envAudience, "Staging AUTH0_AUDIENCE untuk klaim aud")
	flag.StringVar(&opts.OutPath, "out", filepath.Join("load-tests", "data", "test-tokens.json"), "Path output file JSON token uji")
	flag.StringVar(&opts.KeyOutPath, "key-out", filepath.Join("load-tests", "data", "loadtest-private.pem"), "Path private key RSA PEM (git-ignored)")
	flag.StringVar(&opts.B64OutPath, "b64-out", filepath.Join("load-tests", "data", "loadtest-public.b64"), "Path output public key Base64 1-baris")
	flag.DurationVar(&opts.TTL, "ttl", 24*time.Hour, "Masa berlaku token JWT")
	flag.IntVar(&opts.Mothers, "mothers", 40, "Jumlah akun ibu yang dibuat")
	flag.IntVar(&opts.Caregivers, "caregivers", 10, "Jumlah akun pengasuh yang dibuat")
	flag.BoolVar(&opts.RegenKey, "regen-key", false, "Buat ulang private key baru walaupun file key sudah ada")
	flag.Parse()

	opts.Domain = strings.TrimSpace(strings.TrimSuffix(strings.TrimPrefix(opts.Domain, "https://"), "/"))
	opts.Audience = strings.TrimSpace(opts.Audience)
	return opts
}

func run(opts tokenOptions) error {
	if opts.Domain == "" {
		return errors.New("flag -domain (atau env AUTH0_DOMAIN) wajib diisi agar klaim iss cocok dengan staging")
	}
	if opts.Audience == "" {
		return errors.New("flag -audience (atau env AUTH0_AUDIENCE) tidak boleh kosong")
	}
	if opts.Mothers < 1 || opts.Caregivers < 0 {
		return errors.New("jumlah mothers minimal 1 dan caregivers tidak boleh negatif")
	}

	privKey, reused, err := loadOrCreatePrivateKey(opts.KeyOutPath, opts.RegenKey)
	if err != nil {
		return err
	}

	pubB64, err := encodePublicKeyB64(&privKey.PublicKey)
	if err != nil {
		return err
	}

	if err := writeTextFile(opts.B64OutPath, pubB64+"\n", 0644); err != nil {
		return fmt.Errorf("tulis public key base64: %w", err)
	}

	data, err := buildTestData(privKey, opts, time.Now())
	if err != nil {
		return err
	}

	payload, err := json.MarshalIndent(data, "", "  ")
	if err != nil {
		return fmt.Errorf("marshal JSON token: %w", err)
	}
	if err := writeTextFile(opts.OutPath, string(payload)+"\n", 0600); err != nil {
		return fmt.Errorf("tulis file token: %w", err)
	}

	keyAction := "dibuat baru"
	if reused {
		keyAction = "dipakai ulang"
	}
	fmt.Printf("Private key %s: %s\n", keyAction, opts.KeyOutPath)
	fmt.Printf("Token uji (%d ibu, %d pengasuh) ditulis ke: %s\n", len(data.Mothers), len(data.Caregivers), opts.OutPath)
	fmt.Printf("Public key Base64 ditulis ke: %s\n\n", opts.B64OutPath)
	fmt.Printf("Salin baris berikut ke .env.staging VPS:\nLOADTEST_PUBLIC_KEY_B64=%s\n", pubB64)
	return nil
}

func loadOrCreatePrivateKey(keyPath string, forceRegen bool) (*rsa.PrivateKey, bool, error) {
	if !forceRegen {
		if existing, err := readPrivateKeyPEM(keyPath); err == nil {
			return existing, true, nil
		} else if !errors.Is(err, os.ErrNotExist) {
			return nil, false, err
		}
	}

	privKey, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		return nil, false, fmt.Errorf("generate RSA keypair: %w", err)
	}

	pemBytes := pem.EncodeToMemory(&pem.Block{
		Type:  "RSA PRIVATE KEY",
		Bytes: x509.MarshalPKCS1PrivateKey(privKey),
	})
	if err := writeTextFile(keyPath, string(pemBytes), 0600); err != nil {
		return nil, false, fmt.Errorf("simpan private key: %w", err)
	}
	return privKey, false, nil
}

func readPrivateKeyPEM(keyPath string) (*rsa.PrivateKey, error) {
	raw, err := os.ReadFile(keyPath)
	if err != nil {
		return nil, err
	}
	block, _ := pem.Decode(raw)
	if block == nil {
		return nil, fmt.Errorf("file %s bukan PEM yang valid", keyPath)
	}
	if priv, err := x509.ParsePKCS1PrivateKey(block.Bytes); err == nil {
		return priv, nil
	}
	parsed, err := x509.ParsePKCS8PrivateKey(block.Bytes)
	if err != nil {
		return nil, fmt.Errorf("parse private key %s: %w", keyPath, err)
	}
	priv, ok := parsed.(*rsa.PrivateKey)
	if !ok {
		return nil, fmt.Errorf("key pada %s bertipe %T, bukan *rsa.PrivateKey", keyPath, parsed)
	}
	return priv, nil
}

func encodePublicKeyB64(pub *rsa.PublicKey) (string, error) {
	der, err := x509.MarshalPKIXPublicKey(pub)
	if err != nil {
		return "", fmt.Errorf("marshal public key: %w", err)
	}
	pemBytes := pem.EncodeToMemory(&pem.Block{
		Type:  "PUBLIC KEY",
		Bytes: der,
	})
	return base64.StdEncoding.EncodeToString(pemBytes), nil
}

func buildTestData(privKey *rsa.PrivateKey, opts tokenOptions, now time.Time) (*testData, error) {
	result := &testData{
		Mothers:    make([]accountData, 0, opts.Mothers),
		Caregivers: make([]accountData, 0, opts.Caregivers),
	}

	for i := 1; i <= opts.Mothers; i++ {
		spec := userSpec{
			Auth0ID:  fmt.Sprintf("auth0|loadtest-mother-%02d", i),
			Email:    fmt.Sprintf("loadtest.mother.%04d@nusagizi.test", i),
			Username: fmt.Sprintf("loadtest_mother_%02d", i),
			Child:    seedChildForIndex(i),
		}
		tok, err := signUserToken(privKey, opts, spec, now)
		if err != nil {
			return nil, err
		}
		result.Mothers = append(result.Mothers, accountData{
			Auth0ID:  spec.Auth0ID,
			Token:    tok,
			Children: []childData{spec.Child},
		})
	}

	for i := 1; i <= opts.Caregivers; i++ {
		spec := userSpec{
			Auth0ID:  fmt.Sprintf("auth0|loadtest-caregiver-%02d", i),
			Email:    fmt.Sprintf("loadtest.caregiver.%02d@nusagizi.test", i),
			Username: fmt.Sprintf("loadtest_caregiver_%02d", i),
			Child:    seedChildForIndex(i),
		}
		tok, err := signUserToken(privKey, opts, spec, now)
		if err != nil {
			return nil, err
		}
		result.Caregivers = append(result.Caregivers, accountData{
			Auth0ID:  spec.Auth0ID,
			Token:    tok,
			Children: []childData{spec.Child},
		})
	}

	return result, nil
}

// seedChildForIndex mirrors the deterministic UUIDs seeded by seed-loadtest.sql for day 0.
func seedChildForIndex(i int) childData {
	childHex := fmt.Sprintf("%012x", i)
	day0Hex := fmt.Sprintf("%012x", i*10)
	return childData{
		ID: "30000000-0000-4000-8000-" + childHex,
		Recipes: []string{
			"50000000-0000-4000-8000-" + day0Hex,
			"60000000-0000-4000-8000-" + day0Hex,
			"70000000-0000-4000-8000-" + day0Hex,
		},
	}
}

func signUserToken(privKey *rsa.PrivateKey, opts tokenOptions, spec userSpec, now time.Time) (string, error) {
	claims := jwt.MapClaims{
		"iss":            "https://" + opts.Domain + "/",
		"aud":            []string{opts.Audience},
		"sub":            spec.Auth0ID,
		"iat":            now.Add(-clockSkewBackdate).Unix(),
		"exp":            now.Add(opts.TTL).Unix(),
		customClaimEmail: spec.Email,
		customClaimUser:  spec.Username,
	}

	token := jwt.NewWithClaims(jwt.SigningMethodRS256, claims)
	token.Header["kid"] = defaultKeyID

	signed, err := token.SignedString(privKey)
	if err != nil {
		return "", fmt.Errorf("sign token for %s: %w", spec.Auth0ID, err)
	}
	return signed, nil
}

func writeTextFile(path, content string, perm os.FileMode) error {
	if err := os.MkdirAll(filepath.Dir(path), 0755); err != nil {
		return err
	}
	return os.WriteFile(path, []byte(content), perm)
}
