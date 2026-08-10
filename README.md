# iPoGoModFramework

A framework for building a modified iPoGo IPA with a custom dynamic library that provides an overlay for human-in-the-loop control and automation.

## �� ⚠��️ Important Notes

- This framework is for **educational purposes only**. Modifying game clients may violate the game's Terms of Service and could result in account bans.
- You are responsible for ensuring you have the legal right to modify and use the iPoGo IPA.
- The project does not provide or condone the distribution of copyrighted game assets.
- Always use a secondary/test account when experimenting with modified clients.

## Repository Contents

- `OverlayDylib/` - Objective-C source code for the dynamic library
- `build_ipa.sh` - Script to inject the dylib into an iPoGo IPA and re-sign it
- `build_dylib.sh` - Script to compile the dylib (requires macOS with Xcode)
- Documentation files detailing usage and implementation

## Prerequisites for Local Build (macOS Only)

To build this project locally, you need:
- macOS with Xcode installed (from the App Store)
- Xcode command line tools: `xcode-select --install`
- A decrypted iPoGo IPA (legally obtained)
- Apple Developer certificate for code signing (for installation on non-jailbroken devices)
- Optional but recommended: [insert_dylib](https://github.com/Tyilo/insert_dylib) or `optool`

## Using Codemagic for Automated Builds

This repository is configured to work with [Codemagic](https://codemagic.io/) for automated builds in a macOS environment.

### Setup Steps

1. **Fork or clone this repository** to your GitHub account (preferably a private repository).

2. **Add required environment variables** in Codemagic:
   - `FLIPPER_VERSION` (if needed, but not used directly)
   - More importantly, you'll need to provide:
     - The decrypted iPoGo IPA (as a build artifact or via secure file transfer)
     - Apple Developer credentials (for signing)

3. **Configure the Codemagic workflow** (see `codemagic.yaml`):
   - The workflow assumes you will make the decrypted IPA available as an artifact or input.
   - Signing credentials should be stored as encrypted environment variables.

### Environment Variables for Codemagic

| Variable Name | Description | Example/Format |
|---------------|-------------|----------------|
| `IPOGO_IPA_URL` | Direct download link to your decrypted iPoGo IPA (must be accessible during build) | `https://example.com/path/to/ipogo.ipa` |
| `IPOGO_IPA_PATH` | If uploading IPA as artifact in previous step, the path within the workspace | `./artifacts/decrypted_ipa.ipa` |
| `APPLE_CERTIFICATE` | Base64-encoded .p12 certificate | (Base64 string) |
| `APPLE_CERTIFICATE_PASSWORD` | Password for the .p12 certificate | `your_password` |
| `APPLE_PROVISIONING_PROFILE` | Base64-encoded .mobileprovision file | (Base64 string) |
| `CODESIGN_IDENTITY` | The signing identity to use (as it appears in keychain) | `Apple Development: Your Name (TEAMID)` |
| `BUNDLE_ID_SUFFIX` | Suffix for bundle ID (optional, default: `mod`) | `mod` |

### How to Provide the Decrypted IPA Securely

**Option 1: Pre-upload as Codemagic artifact**
1. Upload your decrypted IPA to Codemagic's artifact storage in a separate workflow or manually.
2. Reference it in subsequent workflows using the artifact download step.

**Option 2: Secure file transfer during build**
- Use Codemagic's [SSH](https://codemagic.io/yaml/basics/#ssh) or [SFTP](https://codemagic.io/yaml/basics/#sftp) steps to retrieve the IPA from a secure server.
- **Never** commit or expose the IPA in the repository.

### Workflow Steps in `codemagic.yaml`

1. **Install dependencies** (if any beyond Xcode)
2. **Decrypt and install credentials**:
   - Decode `APPLE_CERTIFICATE` to a temporary .p12 file
   - Import it into the macOS keychain
   - Decode `APPLE_PROVISIONING_PROFILE` and copy to `~/Library/MobileDevice/Provisioning Profiles/`
3. **Build the dylib**:
   - Copy improved source files to active locations
   - Run `./build_dylib.sh`
4. **Build the IPA**:
   - Download or locate the decrypted IPA
   - Run `./build_ipa.sh` with the IPA, built dylib, output name, bundle suffix, and signing identity
5. **Export the resulting IPA** as an artifact

### Example `codemagic.yaml`

See the file in this repository for a complete example.

## Local Build Instructions (if you have macOS)

```bash
# 1. Clone this repository
git clone https://github.com/yourusername/iPoGoModFramework.git
cd iPoGoModFramework

# 2. Replace source with improved versions (if not already done)
cd OverlayDylib
cp OverlayDylib_Improved.m OverlayDylib.m
cp OverlayDylib_Improved.h OverlayDylib.h

# 3. Build the dylib
./build_dylib.sh
# Output: libOverlayDylib.dylib

# 4. Build the IPA (requires your decrypted IPA and signing identity)
cd ..
./build_ipa.sh /path/to/your/decrypted/iPoGo.ipa ./OverlayDylib/libOverlayDylib.dylib iPoGoMod.ipa com.pgo.mod "Apple Development: Your Name (TEAMID)"

# 5. Install the resulting iPoGoMod.ipa on your device using AltStore, SideStore, or similar
```

## Implementation Notes

The source code in `OverlayDylib_Improved.m` includes:
- Professional method swizzling hook architecture (templates for actual iPoGo functions)
- Configurable catch preference system (Max IV, Max CP, Candy farming, Shiny-only)
- Proper memory management and error handling
- Retains simulation hooks for UI testing (to be replaced with real game hooks)

## Finding iPoGo Functions to Hook

Activate the framework by replacing the template hooks in `installGameHooks()` with actual iPoGo class and method names. See `IMPLMENTATION_GUIDE.md` for detailed strategies on identifying these functions through reverse engineering.

## Legal Disclaimer

This tool is provided for educational purposes only. The author does not condone cheating, violating terms of service, or illegal activities. Use at your own risk. You are solely responsible for complying with all applicable laws and the game's terms of service.

## Credits

Original framework structure and concepts by the iPoGoModFramework project.
Improved source code and build automation by [Your Name/Handle].