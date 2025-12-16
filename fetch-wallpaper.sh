#!/bin/bash

# Wallpaper Fetcher - Fetches random wallpapers from GitHub repos
# Author: Auto-generated
# Description: Downloads a random wallpaper from configured GitHub repositories
#              and sets it as the macOS desktop wallpaper

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WALLPAPER_DIR="$HOME/.wallpapers"
LOG_FILE="$HOME/.wallpapers/wallpaper-fetcher.log"
CONFIG_FILE="$SCRIPT_DIR/repos.txt"
CURRENT_WALLPAPER="$WALLPAPER_DIR/wallpaper_$(date +%s).jpg"

# Supported image extensions
IMAGE_EXTENSIONS=("jpg" "jpeg" "png" "webp" "heic")

# Create necessary directories
mkdir -p "$WALLPAPER_DIR"

# Logging function
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Error handling
error_exit() {
    log "ERROR: $1"
    exit 1
}

# Check if required commands are available
check_dependencies() {
    local deps=("curl" "jq" "osascript")
    for cmd in "${deps[@]}"; do
        if ! command -v "$cmd" &> /dev/null; then
            error_exit "$cmd is not installed. Please install it first."
        fi
    done
}

# Parse Git URL to extract platform, owner and repo
# Returns: "platform|owner/repo" or empty string
parse_git_url() {
    local url="$1"
    # Remove trailing slashes
    url="${url%/}"
    
    # Extract owner/repo from various GitHub URL formats
    if [[ "$url" =~ github\.com[/:]([^/]+)/([^/]+)(\.git)?$ ]]; then
        echo "github|${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    # Extract owner/repo from GitLab URL formats
    elif [[ "$url" =~ gitlab\.com[/:]([^/]+)/([^/]+)(\.git)?$ ]]; then
        echo "gitlab|${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    else
        echo ""
    fi
}

# Fetch list of image files from a repository
# Arguments: platform repo_path
fetch_repo_images() {
    local platform="$1"
    local repo="$2"
    local images=()
    
    log "Fetching images from $platform repository: $repo"
    
    local api_url=""
    local response=""
    
    if [ "$platform" = "github" ]; then
        # Use GitHub API to recursively get all files
        api_url="https://api.github.com/repos/$repo/git/trees/main?recursive=1"
        response=$(curl -s -H "Accept: application/vnd.github.v3+json" "$api_url")
        
        # If main doesn't exist, try master
        if echo "$response" | jq -e '.message' &> /dev/null; then
            api_url="https://api.github.com/repos/$repo/git/trees/master?recursive=1"
            response=$(curl -s -H "Accept: application/vnd.github.v3+json" "$api_url")
        fi
    elif [ "$platform" = "gitlab" ]; then
        # URL encode the repo path
        local encoded_repo=$(echo "$repo" | sed 's/\//%2F/g')
        # Use GitLab API to get repository tree
        api_url="https://gitlab.com/api/v4/projects/$encoded_repo/repository/tree?recursive=true&per_page=100"
        response=$(curl -s "$api_url")
    else
        log "Warning: Unsupported platform: $platform"
        return 1
    fi
    
    # Check for API errors
    if echo "$response" | jq -e '.message' &> /dev/null 2>&1; then
        log "Warning: Could not fetch from $repo - $(echo "$response" | jq -r '.message')"
        return 1
    fi
    
    # Filter for image files (case-insensitive by checking both lowercase and uppercase)
    for ext in "${IMAGE_EXTENSIONS[@]}"; do
        local EXT_UPPER=$(echo "$ext" | tr '[:lower:]' '[:upper:]')
        
        if [ "$platform" = "github" ]; then
            # Check lowercase extension
            local found_images=$(echo "$response" | jq -r ".tree[] | select(.type==\"blob\" and (.path | ascii_downcase | endswith(\".$ext\"))) | .path")
        else
            # GitLab uses different JSON structure
            local found_images=$(echo "$response" | jq -r ".[] | select(.type==\"blob\" and (.path | ascii_downcase | endswith(\".$ext\"))) | .path")
        fi
        
        if [ -n "$found_images" ]; then
            while IFS= read -r line; do
                [ -n "$line" ] && images+=("$line")
            done <<< "$found_images"
        fi
    done
    
    # Return images as newline-separated list
    printf '%s\n' "${images[@]}"
}

# Download image from repository
# Arguments: platform repo file_path output_file
download_image() {
    local platform="$1"
    local repo="$2"
    local file_path="$3"
    local output_file="$4"
    
    local raw_url=""
    
    if [ "$platform" = "github" ]; then
        # Try main branch first
        raw_url="https://raw.githubusercontent.com/$repo/main/$file_path"
        log "Downloading: $raw_url"
        
        if ! curl -f -s -L "$raw_url" -o "$output_file" 2>/dev/null; then
            # Try master branch
            raw_url="https://raw.githubusercontent.com/$repo/master/$file_path"
            log "Retrying with master branch: $raw_url"
            
            if ! curl -f -s -L "$raw_url" -o "$output_file" 2>/dev/null; then
                return 1
            fi
        fi
    elif [ "$platform" = "gitlab" ]; then
        # URL encode the repo and file path
        local encoded_repo=$(echo "$repo" | sed 's/\//%2F/g')
        local encoded_path=$(echo "$file_path" | sed 's/\//%2F/g')
        
        # Try main branch first
        raw_url="https://gitlab.com/api/v4/projects/$encoded_repo/repository/files/$encoded_path/raw?ref=main"
        log "Downloading: $raw_url"
        
        if ! curl -f -s -L "$raw_url" -o "$output_file" 2>/dev/null; then
            # Try master branch
            raw_url="https://gitlab.com/api/v4/projects/$encoded_repo/repository/files/$encoded_path/raw?ref=master"
            log "Retrying with master branch"
            
            if ! curl -f -s -L "$raw_url" -o "$output_file" 2>/dev/null; then
                return 1
            fi
        fi
    else
        return 1
    fi
    
    return 0
}

# Set wallpaper on macOS
set_wallpaper() {
    local image_path="$1"
    
    log "Setting wallpaper: $image_path"
    
    # Use sqlite to directly modify the wallpaper database (most reliable method)
    sqlite3 ~/Library/Application\ Support/Dock/desktoppicture.db "UPDATE data SET value = '$image_path'" 2>/dev/null
    
    # Also use AppleScript for immediate visual feedback
    osascript <<EOF 2>/dev/null
tell application "System Events"
    tell every desktop
        set picture to POSIX file "$image_path"
    end tell
end tell
EOF
    
    # Force refresh by restarting Dock
    killall Dock
    
    log "Wallpaper database updated and Dock restarted"
    return 0
}

# Main function
main() {
    log "==================== Starting Wallpaper Fetcher ===================="
    
    # Check dependencies
    check_dependencies
    
    # Check if config file exists
    if [ ! -f "$CONFIG_FILE" ]; then
        error_exit "Configuration file not found: $CONFIG_FILE"
    fi
    
    # Read repositories from config file
    local repos=()
    while IFS= read -r line; do
        # Skip empty lines and comments
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        
        # Parse Git URL (GitHub or GitLab)
        local repo=$(parse_git_url "$line")
        if [ -n "$repo" ]; then
            repos+=("$repo")
        fi
    done < "$CONFIG_FILE"
    
    if [ ${#repos[@]} -eq 0 ]; then
        error_exit "No valid repositories found in $CONFIG_FILE"
    fi
    
    log "Found ${#repos[@]} repositories"
    
    # Collect all images from all repositories
    local all_images=()
    for repo_entry in "${repos[@]}"; do
        local platform="${repo_entry%%|*}"
        local repo="${repo_entry#*|}"
        
        local images=$(fetch_repo_images "$platform" "$repo")
        if [ -n "$images" ]; then
            while IFS= read -r img; do
                [ -n "$img" ] && all_images+=("$platform|$repo|$img")
            done <<< "$images"
        fi
    done
    
    if [ ${#all_images[@]} -eq 0 ]; then
        error_exit "No images found in any repository"
    fi
    
    log "Found ${#all_images[@]} total images"
    
    # Select a random image
    local random_index=$((RANDOM % ${#all_images[@]}))
    local selected="${all_images[$random_index]}"
    
    # Split the selected entry: platform|repo|path
    local selected_platform=$(echo "$selected" | cut -d'|' -f1)
    local selected_repo=$(echo "$selected" | cut -d'|' -f2)
    local selected_path=$(echo "$selected" | cut -d'|' -f3-)
    
    log "Selected random image: $selected_path from $selected_platform/$selected_repo"
    
    # Download the image
    if download_image "$selected_platform" "$selected_repo" "$selected_path" "$CURRENT_WALLPAPER"; then
        log "Download successful"
    else
        error_exit "Failed to download image"
    fi
    
    # Set as wallpaper
    if set_wallpaper "$CURRENT_WALLPAPER"; then
        log "Wallpaper changed successfully"
    else
        error_exit "Failed to set wallpaper"
    fi
    
    # Clean up old wallpaper files (keep only the latest 5)
    log "Cleaning up old wallpaper files..."
    ls -t "$WALLPAPER_DIR"/wallpaper_*.jpg 2>/dev/null | tail -n +6 | xargs rm -f 2>/dev/null
    
    log "==================== Wallpaper Fetcher Completed ===================="
}

# Run main function
main "$@"
