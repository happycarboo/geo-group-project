#!/usr/bin/env python3
"""
Hawker Centres Geo-location Lookup Script
Extracts postal codes from ListofGovernmentMarketsHawkerCentres.csv
and geocodes them using OneMap API
"""

import csv
import urllib.request
import urllib.parse
import json
import re
import time
from typing import Optional, Tuple

# OneMap API endpoint
ONEMAP_SEARCH_URL = "https://www.onemap.gov.sg/api/common/elastic/search"

def extract_postal_code(location: str) -> Optional[str]:
    """
    Extract postal code from location string.
    Format: S(XXXXXX) or S(XXXXXX/XXXXXX)
    Returns the first postal code found (or first if multiple)
    """
    if not location or location.strip() == '':
        return None
    
    # Pattern to match S(XXXXXX) format
    pattern = r'S\((\d{6})'
    matches = re.findall(pattern, location)
    
    if matches:
        postal_code = matches[0]  # Take the first postal code
        # Ensure it's 6 digits (add leading 0 if needed)
        if len(postal_code) == 5:
            postal_code = '0' + postal_code
        return postal_code
    
    return None

def get_geo_info(postal_code: str) -> Tuple[Optional[float], Optional[float], str, Optional[str]]:
    """
    Get geo-location information for a postal code using OneMap API.
    
    Returns:
        (latitude, longitude, status, address)
    """
    if not postal_code:
        return None, None, "No postal code", None
    
    try:
        # Prepare search parameters
        params = {
            'searchVal': postal_code,
            'returnGeom': 'Y',
            'getAddrDetails': 'Y',
            'pageNum': '1'
        }
        
        # Build URL with query parameters
        query_string = urllib.parse.urlencode(params)
        url = f"{ONEMAP_SEARCH_URL}?{query_string}"
        
        # Make API request
        request = urllib.request.Request(url)
        request.add_header('User-Agent', 'Mozilla/5.0')
        
        with urllib.request.urlopen(request, timeout=10) as response:
            data = json.loads(response.read().decode('utf-8'))
        
        # Check if results found
        if data.get('found', 0) > 0 and len(data.get('results', [])) > 0:
            result = data['results'][0]  # Take first result
            
            latitude = float(result.get('LATITUDE', 0))
            longitude = float(result.get('LONGITUDE', 0))
            address = result.get('ADDRESS', '')
            
            return latitude, longitude, "Success", address
        else:
            return None, None, "No results", None
            
    except urllib.error.HTTPError as e:
        return None, None, "API Error", None
    except urllib.error.URLError as e:
        return None, None, "Connection Error", None
    except Exception as e:
        return None, None, "Error", None

def main():
    """Main function to process hawker centres data"""
    
    # File paths
    input_file = "Eat/ListofGovernmentMarketsHawkerCentres.csv"
    output_file = "Eat/ListofGovernmentMarketsHawkerCentres_with_geo.csv"
    
    print("=" * 60)
    print("HAWKER CENTRES GEO-LOCATION LOOKUP")
    print("=" * 60)
    
    # Load data
    print(f"\n1. Loading data from {input_file}...")
    try:
        rows = []
        with open(input_file, 'r', encoding='utf-8') as f:
            reader = csv.DictReader(f)
            fieldnames = reader.fieldnames
            for row in reader:
                rows.append(row)
        print(f"   Loaded {len(rows)} hawker centres")
    except FileNotFoundError:
        print(f"   ERROR: File not found: {input_file}")
        return
    except Exception as e:
        print(f"   ERROR: Failed to load file: {str(e)}")
        return
    
    # Extract postal codes and initialize new columns
    print("\n2. Extracting postal codes from location addresses...")
    postal_codes_extracted = 0
    
    for row in rows:
        location = row.get('location_of_centre', '')
        postal_code = extract_postal_code(location)
        row['postal_code'] = postal_code if postal_code else ''
        
        if postal_code:
            postal_codes_extracted += 1
        
        # Initialize new columns
        row['latitude'] = ''
        row['longitude'] = ''
        row['geo_lookup_status'] = 'Pending'
        row['geo_address'] = ''
    
    print(f"   Extracted postal codes: {postal_codes_extracted} / {len(rows)}")
    
    # Geocode each entry
    print("\n3. Geocoding postal codes using OneMap API...")
    print("   (This may take a few minutes...)\n")
    
    success_count = 0
    failed_count = 0
    
    for idx, row in enumerate(rows, 1):
        postal_code = row['postal_code']
        centre_name = row['name_of_centre']
        
        if not postal_code:
            row['geo_lookup_status'] = "No postal code found"
            failed_count += 1
            print(f"   [{idx}/{len(rows)}] {centre_name}: No postal code found")
            continue
        
        print(f"   [{idx}/{len(rows)}] {centre_name}: Postal {postal_code}...", end=' ', flush=True)
        
        latitude, longitude, status, address = get_geo_info(postal_code)
        
        if latitude is not None and longitude is not None:
            row['latitude'] = str(latitude)
            row['longitude'] = str(longitude)
        else:
            row['latitude'] = ''
            row['longitude'] = ''
        
        row['geo_lookup_status'] = status
        row['geo_address'] = address if address else ''
        
        if status == "Success":
            success_count += 1
            print(f"✓ Success (Lat: {latitude:.6f}, Lng: {longitude:.6f})")
        else:
            failed_count += 1
            print(f"✗ {status}")
        
        # Rate limiting - be respectful to the API
        time.sleep(0.5)  # 500ms delay between requests
    
    # Summary
    print("\n" + "=" * 60)
    print("GEOCODING SUMMARY")
    print("=" * 60)
    print(f"Total hawker centres: {len(rows)}")
    print(f"Successfully geocoded: {success_count} ({success_count/len(rows)*100:.1f}%)")
    print(f"Failed: {failed_count} ({failed_count/len(rows)*100:.1f}%)")
    
    # Show failed entries
    failed_entries = [r for r in rows if r['geo_lookup_status'] != 'Success']
    if len(failed_entries) > 0:
        print(f"\nFailed entries:")
        for row in failed_entries:
            print(f"  - {row['name_of_centre']}: {row['geo_lookup_status']}")
    
    # Prepare output fieldnames
    output_fieldnames = [
        'name_of_centre',
        'location_of_centre',
        'postal_code',
        'latitude',
        'longitude',
        'geo_lookup_status',
        'geo_address',
        'type_of_centre',
        'owner',
        'no_of_stalls',
        'no_of_cooked_food_stalls',
        'no_of_mkt_produce_stalls'
    ]
    
    # Save results
    print(f"\n4. Saving results to {output_file}...")
    try:
        with open(output_file, 'w', encoding='utf-8', newline='') as f:
            writer = csv.DictWriter(f, fieldnames=output_fieldnames)
            writer.writeheader()
            writer.writerows(rows)
        print(f"   ✓ Saved successfully!")
        print(f"\n   Output file: {output_file}")
        print(f"   Total records: {len(rows)}")
        print(f"   Successfully geocoded: {success_count}")
    except Exception as e:
        print(f"   ERROR: Failed to save file: {str(e)}")
        return
    
    print("\n" + "=" * 60)
    print("PROCESS COMPLETE!")
    print("=" * 60)

if __name__ == "__main__":
    main()
