package main

import (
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

	fs := http.FileServer(http.Dir("./data/"))
	r.PathPrefix("/").Handler(http.StripPrefix("/", fs))

	r.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/" {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte("Hello, Microservice on Go!"))
			return
		}
	}).Methods("GET")

	r.HandleFunc("/upload_avatar", uploadAvatar).Methods("POST")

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
