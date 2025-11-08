#!/usr/bin/env python3
"""
Fix Failed Hawker Centres Geo-location
Attempts to geocode the 3 failed entries using alternative postal codes
"""

import csv
import urllib.request
import urllib.parse
import json
import time

ONEMAP_SEARCH_URL = "https://www.onemap.gov.sg/api/common/elastic/search"

def get_geo_info(postal_code: str):
    """Get geo-location information for a postal code using OneMap API."""
    if not postal_code:
        return None, None, "No postal code", None
    
    try:
        params = {
            'searchVal': postal_code,
            'returnGeom': 'Y',
            'getAddrDetails': 'Y',
            'pageNum': '1'
        }
        
        query_string = urllib.parse.urlencode(params)
        url = f"{ONEMAP_SEARCH_URL}?{query_string}"
        
        request = urllib.request.Request(url)
        request.add_header('User-Agent', 'Mozilla/5.0')
        
        with urllib.request.urlopen(request, timeout=10) as response:
            data = json.loads(response.read().decode('utf-8'))
        
        if data.get('found', 0) > 0 and len(data.get('results', [])) > 0:
            result = data['results'][0]
            latitude = float(result.get('LATITUDE', 0))
            longitude = float(result.get('LONGITUDE', 0))
            address = result.get('ADDRESS', '')
            return latitude, longitude, "Success", address
        else:
            return None, None, "No results", None
            
    except Exception as e:
        return None, None, "Error", None

# Manual fixes - trying alternative postal codes
manual_fixes = {
    "Market Street Food Centre": ["048940", "48940"],
    "Blk 4A Woodlands Centre Road": ["731004", "73004"],
    "Blks 1A/ 2A/ 3A Commonwealth Drive": ["141001", "141002", "141003", "41001", "41002", "41003"]
}

print("=" * 60)
print("FIXING FAILED HAWKER CENTRES")
print("=" * 60)

# Load the file
input_file = "Eat/ListofGovernmentMarketsHawkerCentres_with_geo.csv"
output_file = "Eat/ListofGovernmentMarketsHawkerCentres_with_geo.csv"

rows = []
with open(input_file, 'r', encoding='utf-8') as f:
    reader = csv.DictReader(f)
    fieldnames = reader.fieldnames
    for row in reader:
        rows.append(row)

# Fix failed entries
print("\nAttempting to fix failed entries...\n")

for row in rows:
    name = row['name_of_centre']
    if name in manual_fixes:
        postal_codes_to_try = manual_fixes[name]
        print(f"Trying alternative postal codes for {name}...")
        
        for postal_code in postal_codes_to_try:
            # Ensure 6 digits
            if len(postal_code) == 5:
                postal_code = '0' + postal_code
            
            print(f"  Trying postal code {postal_code}...", end=' ')
            latitude, longitude, status, address = get_geo_info(postal_code)
            
            if status == "Success":
                row['postal_code'] = postal_code
                row['latitude'] = str(latitude)
                row['longitude'] = str(longitude)
                row['geo_lookup_status'] = status
                row['geo_address'] = address
                print(f"✓ Success!")
                break
            else:
                print(f"✗ {status}")
            
            time.sleep(0.5)

# Save updated file
print("\nSaving updated file...")
with open(output_file, 'w', encoding='utf-8', newline='') as f:
    writer = csv.DictWriter(f, fieldnames=fieldnames)
    writer.writeheader()
    writer.writerows(rows)

print("✓ File updated!")

# Show final status
failed = [r for r in rows if r['geo_lookup_status'] != 'Success']
success = len(rows) - len(failed)

print(f"\nFinal Status:")
print(f"  Total: {len(rows)}")
print(f"  Success: {success} ({success/len(rows)*100:.1f}%)")
print(f"  Failed: {len(failed)} ({len(failed)/len(rows)*100:.1f}%)")

if failed:
    print("\nStill failed:")
    for row in failed:
        print(f"  - {row['name_of_centre']}: {row['geo_lookup_status']}")

print("\n" + "=" * 60)

