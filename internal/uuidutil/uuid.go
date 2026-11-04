package uuidutil

import "github.com/google/uuid"

// ToStrings converts UUIDs to strings for pgx-compatible array parameters.
func ToStrings(ids []uuid.UUID) []string {
	strs := make([]string, len(ids))
	for i, id := range ids {
		strs[i] = id.String()
	}
	return strs
}
