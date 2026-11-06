package models

type Notif struct {
	Type  string            `json:"type"`
	Title string            `json:"title"`
	Body  string            `json:"body"`
	Extra map[string]string `json:"extra,omitempty"`
}
