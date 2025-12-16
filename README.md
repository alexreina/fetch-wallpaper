# Wallpaper Fetcher for macOS

A shell script that automatically fetches random wallpapers from GitHub repositories and sets them as your macOS desktop wallpaper.

## Features

- 🎲 Randomly selects wallpapers from multiple GitHub and GitLab repositories
- 🖼️ Supports JPG, PNG, WEBP, and HEIC image formats
- 🔄 Works with both `main` and `master` branch names
- 📝 Comprehensive logging for troubleshooting
- ⏰ Cron-job compatible for automated daily wallpaper changes
- 🖥️ Sets wallpaper across all displays
- 🌐 Supports both GitHub and GitLab platforms

## Requirements

- macOS (tested on modern versions)
- `curl` (pre-installed on macOS)
- `jq` - JSON processor
- `osascript` (pre-installed on macOS)

### Installing jq

If you don't have `jq` installed, you can install it using Homebrew:

```bash
brew install jq
```

Or download it from: https://stedolan.github.io/jq/

## Setup

### 1. Make the script executable

```bash
chmod +x wallpaper-fetcher.sh
```

### 2. Configure your repositories

Edit the `repos.txt` file and add your GitHub or GitLab repository URLs (one per line):

```bash
nano repos.txt
```

Example configuration:
```
https://github.com/username/wallpaper-collection-1
https://github.com/username/nature-wallpapers
https://gitlab.com/username/my-wallpapers
https://github.com/anotheruser/minimal-wallpapers
```

The script will search for all image files (jpg, jpeg, png, webp, heic) in these repositories.

### 3. Test the script

Run the script manually to make sure it works:

```bash
./wallpaper-fetcher.sh
```

Check the log file for any issues:
```bash
cat ~/.wallpapers/wallpaper-fetcher.log
```

## Setting Up Daily Cron Job (6 PM)

### Option 1: Using crontab (Traditional)

1. Open your crontab file:
```bash
crontab -e
```

2. Add this line to run the script daily at 6 PM:
```cron
0 18 * * * /Users/alex/Documents/my-wallpaper/wallpaper-fetcher.sh >> /Users/alex/.wallpapers/cron.log 2>&1
```

3. Save and exit (in vim: press `Esc`, type `:wq`, press `Enter`)

### Option 2: Using launchd (Recommended for macOS)

macOS prefers using `launchd` over `cron`. Here's how to set it up:

1. Create a launch agent file:

```bash
nano ~/Library/LaunchAgents/com.user.wallpaper-fetcher.plist
```

2. Add the following content:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.user.wallpaper-fetcher</string>
    
    <key>ProgramArguments</key>
    <array>
        <string>/Users/alex/Documents/my-wallpaper/wallpaper-fetcher.sh</string>
    </array>
    
    <key>StartCalendarInterval</key>
    <dict>
        <key>Hour</key>
        <integer>18</integer>
        <key>Minute</key>
        <integer>0</integer>
    </dict>
    
    <key>StandardOutPath</key>
    <string>/Users/alex/.wallpapers/launchd.log</string>
    
    <key>StandardErrorPath</key>
    <string>/Users/alex/.wallpapers/launchd.error.log</string>
    
    <key>RunAtLoad</key>
    <false/>
</dict>
</plist>
```

3. Load the launch agent:

```bash
launchctl load ~/Library/LaunchAgents/com.user.wallpaper-fetcher.plist
```

4. Verify it's loaded:

```bash
launchctl list | grep wallpaper
```

### Managing the launchd job

- **Stop the job:**
  ```bash
  launchctl unload ~/Library/LaunchAgents/com.user.wallpaper-fetcher.plist
  ```

- **Restart the job:**
  ```bash
  launchctl unload ~/Library/LaunchAgents/com.user.wallpaper-fetcher.plist
  launchctl load ~/Library/LaunchAgents/com.user.wallpaper-fetcher.plist
  ```

- **Test run immediately:**
  ```bash
  launchctl start com.user.wallpaper-fetcher
  ```

## File Locations

- **Script:** `~/Documents/my-wallpaper/wallpaper-fetcher.sh`
- **Config:** `~/Documents/my-wallpaper/repos.txt`
- **Wallpapers:** `~/.wallpapers/`
- **Current wallpaper:** `~/.wallpapers/current_wallpaper.jpg`
- **Log file:** `~/.wallpapers/wallpaper-fetcher.log`

## Troubleshooting

### Check logs

```bash
tail -f ~/.wallpapers/wallpaper-fetcher.log
```

### Test GitHub API access

```bash
curl -s https://api.github.com/repos/OWNER/REPO/git/trees/main?recursive=1 | jq .
```

### Common issues

1. **"jq is not installed"** - Install jq using Homebrew: `brew install jq`
2. **"No valid repositories found"** - Check your `repos.txt` file for valid GitHub URLs
3. **API rate limiting** - GitHub API has rate limits for unauthenticated requests (60 per hour). If you hit this limit, wait an hour or add GitHub authentication.
4. **Permission denied** - Make sure the script is executable: `chmod +x wallpaper-fetcher.sh`

### Adding GitHub Authentication (Optional)

To increase API rate limits from 60 to 5000 requests per hour:

1. Create a GitHub Personal Access Token at: https://github.com/settings/tokens
2. Modify the script to include your token in the API calls

## Customization

### Change wallpaper directory

Edit the `WALLPAPER_DIR` variable in the script:
```bash
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
```

### Add more image formats

Edit the `IMAGE_EXTENSIONS` array in the script:
```bash
IMAGE_EXTENSIONS=("jpg" "jpeg" "png" "webp" "heic" "bmp" "tiff")
```

### Run at different times

For cron:
```cron
# Run at 8 AM
0 8 * * * /path/to/wallpaper-fetcher.sh

# Run every 6 hours
0 */6 * * * /path/to/wallpaper-fetcher.sh
```

For launchd, modify the `StartCalendarInterval` section in the plist file.

## License

Free to use and modify.
