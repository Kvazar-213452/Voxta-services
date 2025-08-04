package main

import (
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"

	"github.com/google/uuid"
	"github.com/gorilla/mux"
	"github.com/joho/godotenv"
)

type AvatarRequest struct {
	Avatar string `json:"avatar"`
}

func main() {
	err := godotenv.Load()
	if err != nil {
		log.Fatal("Ошибка загрузки .env файла")
	}

	portStr := os.Getenv("PORT")
	port, err := strconv.Atoi(portStr)
	if err != nil {
		log.Fatal("Неверный порт в переменной PORT")
	}

	r := mux.NewRouter()

	r.HandleFunc("/upload_avatar", uploadAvatar).Methods("POST")
	r.HandleFunc("/upload_avatar_base64", uploadAvatarBase64).Methods("POST")

	fs := http.FileServer(http.Dir("./data/"))
	r.PathPrefix("/").Handler(http.StripPrefix("/", fs))

	r.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		w.Write([]byte("Hello, Microservice on Go!"))
	}).Methods("GET")

	r.HandleFunc("/upload_avatar", uploadAvatar).Methods("POST")
	r.HandleFunc("/upload_avatar_base64", uploadAvatarBase64).Methods("POST")

	fmt.Printf("server start %d\n", port)
	log.Fatal(http.ListenAndServe(":"+strconv.Itoa(port), r))
}

func uploadAvatar(w http.ResponseWriter, r *http.Request) {
	r.ParseMultipartForm(10 << 20)

	file, handler, err := r.FormFile("avatar")
	if err != nil {
		http.Error(w, "No avatar file uploaded", http.StatusBadRequest)
		return
	}
	defer file.Close()

	mimeType := handler.Header.Get("Content-Type")
	if mimeType == "" {
		http.Error(w, "Cannot determine file type", http.StatusBadRequest)
		return
	}

	var extension string
	if strings.Contains(mimeType, "jpeg") {
		extension = ".jpg"
	} else if strings.Contains(mimeType, "png") {
		extension = ".png"
	} else if strings.Contains(mimeType, "gif") {
		extension = ".gif"
	} else {
		http.Error(w, "Unsupported image type: "+mimeType, http.StatusBadRequest)
		return
	}

	avatarsDir := "data/avatars"
	if err := os.MkdirAll(avatarsDir, 0755); err != nil {
		http.Error(w, "Failed to create avatars directory", http.StatusInternalServerError)
		return
	}

	uniqueFileName := uuid.New().String() + extension
	filePath := filepath.Join(avatarsDir, uniqueFileName)

	dst, err := os.Create(filePath)
	if err != nil {
		http.Error(w, "Failed to create file", http.StatusInternalServerError)
		return
	}
	defer dst.Close()

	_, err = io.Copy(dst, file)
	if err != nil {
		http.Error(w, "Failed to save avatar: "+err.Error(), http.StatusInternalServerError)
		return
	}

	scheme := "http"
	if r.TLS != nil {
		scheme = "https"
	}
	avatarURL := fmt.Sprintf("%s://%s/avatars/%s", scheme, r.Host, uniqueFileName)

	response := map[string]string{"url": avatarURL}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(response)
}

func uploadAvatarBase64(w http.ResponseWriter, r *http.Request) {
	// Додаємо CORS заголовки
	w.Header().Set("Access-Control-Allow-Origin", "*")
	w.Header().Set("Access-Control-Allow-Methods", "POST, OPTIONS")
	w.Header().Set("Access-Control-Allow-Headers", "Content-Type")

	// Обробляємо preflight запити
	if r.Method == "OPTIONS" {
		w.WriteHeader(http.StatusOK)
		return
	}

	// Логуємо запит
	fmt.Printf("Received request to /upload_avatar_base64\n")

	var req AvatarRequest

	// Читаем JSON из тела запроса
	decoder := json.NewDecoder(r.Body)
	if err := decoder.Decode(&req); err != nil {
		fmt.Printf("JSON decode error: %v\n", err)
		http.Error(w, "Invalid JSON: "+err.Error(), http.StatusBadRequest)
		return
	}

	// Проверяем, что avatar не пустой
	if req.Avatar == "" {
		fmt.Printf("Empty avatar data\n")
		http.Error(w, "No avatar data provided", http.StatusBadRequest)
		return
	}

	fmt.Printf("Avatar data length: %d\n", len(req.Avatar))

	// Парсим data URL (data:image/jpeg;base64,...)
	parts := strings.Split(req.Avatar, ",")
	if len(parts) != 2 {
		fmt.Printf("Invalid base64 format, parts: %d\n", len(parts))
		http.Error(w, "Invalid base64 format", http.StatusBadRequest)
		return
	}

	// Извлекаем MIME тип
	mimeTypePart := parts[0]
	base64Data := parts[1]

	fmt.Printf("MIME type: %s\n", mimeTypePart)

	var extension string
	if strings.Contains(mimeTypePart, "jpeg") || strings.Contains(mimeTypePart, "jpg") {
		extension = ".jpg"
	} else if strings.Contains(mimeTypePart, "png") {
		extension = ".png"
	} else if strings.Contains(mimeTypePart, "gif") {
		extension = ".gif"
	} else {
		fmt.Printf("Unsupported MIME type: %s\n", mimeTypePart)
		http.Error(w, "Unsupported image type", http.StatusBadRequest)
		return
	}

	// Декодируем base64
	imageData, err := base64.StdEncoding.DecodeString(base64Data)
	if err != nil {
		fmt.Printf("Base64 decode error: %v\n", err)
		http.Error(w, "Failed to decode base64: "+err.Error(), http.StatusBadRequest)
		return
	}

	fmt.Printf("Decoded image size: %d bytes\n", len(imageData))

	// Создаем директорию для аватаров
	avatarsDir := "data/avatars"
	if err := os.MkdirAll(avatarsDir, 0755); err != nil {
		fmt.Printf("Failed to create directory: %v\n", err)
		http.Error(w, "Failed to create avatars directory", http.StatusInternalServerError)
		return
	}

	uniqueFileName := uuid.New().String() + extension
	filePath := filepath.Join(avatarsDir, uniqueFileName)

	fmt.Printf("Saving to: %s\n", filePath)

	if err := os.WriteFile(filePath, imageData, 0644); err != nil {
		fmt.Printf("Failed to write file: %v\n", err)
		http.Error(w, "Failed to save avatar: "+err.Error(), http.StatusInternalServerError)
		return
	}

	scheme := "http"
	if r.TLS != nil {
		scheme = "https"
	}
	avatarURL := fmt.Sprintf("%s://%s/avatars/%s", scheme, r.Host, uniqueFileName)

	fmt.Printf("Avatar saved successfully: %s\n", avatarURL)

	response := map[string]string{"url": avatarURL}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	json.NewEncoder(w).Encode(response)
}
