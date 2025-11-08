# OneMap API Key / Token Information

This file is for securely storing your OneMap API key or token.

**Important Notes:**
*   **DO NOT** commit this file to public version control (e.g., GitHub) if it contains actual keys.
*   Consider using environment variables for production applications.

## OneMap API Confirmation Code (from registration email)

*   **Confirmation Code:** `P56HU592FGDO0W3NPYBBRSZENJPO3YT6`
*   **Purpose:** Used to complete user registration.
*   **Expiry:** Lasts for 24 hours from the time of registration.

## OneMap API Token (for API usage)

*   **If you have an API token for general usage, place it here:**
    `YOUR_ONEMAP_API_TOKEN_HERE`
*   **Purpose:** Required for certain OneMap APIs (e.g., Coordinate Converters, Reverse Geocode, Routing).
*   **Renewal:** Typically needs to be renewed every three days.
*   **Rate Limit:** 250 calls/min for token-required APIs.

## OneMap API Usage Categories

### APIs that DO NOT require a token (no rate limits):
*   Search
*   Basemaps
*   Mini Map
*   Advanced Mini Map
*   Static Map

### APIs that REQUIRE a token (250 calls/min rate limit):
*   Coordinate Converters
*   Reverse Geocode
*   Themes
*   Routing
*   Planning Area
*   Population Query

## How to use the API Token in Python scripts:

Instead of hardcoding, you can load it from an environment variable or a `.env` file.

**Example using environment variable:**

```python
import os

# Get API token from environment variable
api_token = os.getenv("ONEMAP_API_TOKEN")

if api_token:
    # Initialize your OneMap API client with the token
    # lookup = OneMapPostalLookup(api_token=api_token)
    print("OneMap API token loaded successfully.")
else:
    print("Warning: ONEMAP_API_TOKEN environment variable not set.")
    # Handle cases where token is missing, or proceed with token-free APIs
```

**Example using .env file:**

```python
from dotenv import load_dotenv
import os

# Load environment variables from .env file
load_dotenv()

# Get API token
api_token = os.getenv("ONEMAP_API_TOKEN")
```

## Current Project Usage

In our current project, we're using the **Search API** which doesn't require a token, so our existing scripts will work without modification. However, if you want to use other OneMap services in the future, you'll need to:

1. Complete the registration process using the confirmation code
2. Obtain your API token
3. Update this file with your actual token
4. Modify your Python scripts to use the token

## Security Best Practices

1. **Never commit API keys to version control**
2. **Use environment variables for production**
3. **Rotate tokens regularly**
4. **Monitor API usage and rate limits**
5. **Keep this file in `.gitignore` if using Git**
