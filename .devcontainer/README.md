# Dev Container Setup

This directory contains the VS Code dev container configuration for TransExtension development.

## What's Included

- **Node.js 22** - JavaScript runtime, with npm
- **TypeScript** - Preinstalled in the `typescript-node` image
- **Git** - Version control
- **VS Code Extensions**:
  - EditorConfig for consistent encoding, line endings and indentation
  - markdownlint for Markdown style checks

## How to Use

### First Time Setup

1. **Install Prerequisites** (on your local machine):
   - [VS Code](https://code.visualstudio.com/)
   - [Docker Desktop](https://www.docker.com/products/docker-desktop)
   - [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)

   On Windows, Docker Desktop runs on WSL2. If WSL is not installed yet, run this in
   PowerShell as Administrator, then restart your computer if asked:

   ```powershell
   wsl --install --no-distribution
   ```

   Check Docker works by running this in a new PowerShell window:

   ```powershell
   docker run --rm hello-world
   ```

2. **Open in Container**:
   - Open this project folder in VS Code
   - You'll see a notification: "Folder contains a Dev Container configuration file"
   - Click "Reopen in Container"

   OR

   - Open the VS Code Command Palette: press `Ctrl+Shift+P` (or `F1`)
   - Type "Dev Containers: Reopen in Container"
   - Press Enter

3. **Wait for Setup**:
   - The container will build (first time takes a few minutes)
   - All extensions install automatically
   - When ready, the bottom-left corner shows **Dev Container: TransExtension**

### Daily Development

Open a terminal in VS Code (menu **Terminal → New Terminal**, or `` Ctrl+` ``).
While the project is open in the container, this terminal runs bash inside the
container, not PowerShell on your machine. Use it to confirm you are in the container:

```bash
uname -a   # Linux ...
node -v    # Node from the container
```

Build, test and lint commands will be added here once the project scaffolding exists.

### Rebuilding the Container

If you modify `.devcontainer/devcontainer.json`:

- Open the VS Code Command Palette: press `Ctrl+Shift+P` (or `F1`)
- Type "Dev Containers: Rebuild Container"
- Press Enter

## Troubleshooting

**Container won't build:**

- Ensure Docker Desktop is running ("Engine running" in the Docker Desktop footer)
- Check Docker has enough memory (recommend 4GB+). With WSL2, memory is set in
  `%USERPROFILE%\.wslconfig` (`[wsl2]` section, `memory=4GB`), then run
  `wsl --shutdown` in PowerShell and restart Docker Desktop

**`docker` is not recognized** (in PowerShell or the VS Code terminal):

- Close the terminal and open a new one after installing Docker Desktop
- If VS Code still cannot find Docker, exit VS Code completely (**File → Exit**) and reopen it

**Extensions not appearing:**

- Open the VS Code Command Palette: press `Ctrl+Shift+P` (or `F1`)
- Type "Dev Containers: Rebuild Container"
- Press Enter

**Slow `npm install` or file watching on Windows:**

- Clone the repo inside WSL, or
- Open the VS Code Command Palette (`Ctrl+Shift+P` or `F1`), type
  "Dev Containers: Clone Repository in Container Volume" and press Enter

**Permission issues:**

- The container runs as the `node` user (non-root)
- Files created in the container are owned by this user
