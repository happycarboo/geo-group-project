#!/usr/bin/env python3
"""
Singapore Schools Geo Information Lookup
This script processes all schools from Generalinformationofschools.csv and adds 
latitude and longitude information using the OneMap API.
"""

import pandas as pd
import requests
import json
import time
from typing import Dict, List, Optional, Tuple
import sys

class SchoolsGeoLookup:
    def __init__(self, api_token: str = None):
        """
        Initialize the schools geo lookup
        
        Args:
            api_token (str): OneMap API token (optional for basic search)
        """
        self.api_token = api_token
        self.base_url = "https://www.onemap.gov.sg/api/common/elastic/search"
        self.headers = {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
        }
        if api_token:
            self.headers['Authorization'] = f'Bearer {api_token}'
        
        # Statistics tracking
        self.success_count = 0
        self.failure_count = 0
        self.processed_count = 0
        self.total_schools = 0
    
    def search_postal_code(self, postal_code: str) -> Optional[Dict]:
        """
        Search for geographical information using postal code
        
        Args:
            postal_code (str): Singapore postal code
            
        Returns:
            Dict: API response containing geo information or None if error
        """
        params = {
            'searchVal': postal_code,
            'returnGeom': 'Y',
            'getAddrDetails': 'Y',
            'pageNum': 1
        }
        
        try:
            response = requests.get(self.base_url, params=params, headers=self.headers)
            response.raise_for_status()
            
            data = response.json()
            
            # Check for authentication warning but continue if results available
            if 'error' in data and 'Authentication token missing' in data['error']:
                pass  # Continue processing as results may still be available
            
            if data.get('found', 0) > 0:
                return data
            else:
                return None
                
        except Exception as e:
            print(f"    Error searching postal code {postal_code}: {e}")
            return None
    
    def extract_coordinates(self, api_response: Dict) -> Tuple[Optional[float], Optional[float]]:
        """
        Extract latitude and longitude from API response
        
        Args:
            api_response (Dict): Raw API response
            
        Returns:
            Tuple[Optional[float], Optional[float]]: (latitude, longitude) or (None, None)
        """
        if not api_response or 'results' not in api_response or not api_response['results']:
            return None, None
        
        # Get the first result
        result = api_response['results'][0]
        
        try:
            latitude = float(result.get('LATITUDE', 0)) if result.get('LATITUDE') else None
            longitude = float(result.get('LONGITUDE', 0)) if result.get('LONGITUDE') else None
            return latitude, longitude
        except (ValueError, TypeError):
            return None, None
    
    def process_schools(self, input_file: str, output_file: str) -> Dict:
        """
        Process all schools and add geo information
        
        Args:
            input_file (str): Path to input CSV file
            output_file (str): Path to output CSV file
            
        Returns:
            Dict: Processing statistics
        """
        print("Loading schools data...")
        
        # Load the schools data
        try:
            df = pd.read_csv(input_file)
            self.total_schools = len(df)
            print(f"Loaded {self.total_schools} schools from {input_file}")
        except Exception as e:
            print(f"Error loading CSV file: {e}")
            return {"error": str(e)}
        
        # Add new columns for geo information
        df['latitude'] = None
        df['longitude'] = None
        df['geo_lookup_status'] = 'Not processed'
        df['geo_address'] = ''
        
        print(f"\nStarting geo lookup for {self.total_schools} schools...")
        print("=" * 60)
        
        # Process each school
        for index, row in df.iterrows():
            self.processed_count += 1
            postal_code = str(row['postal_code']).strip()
            school_name = row['school_name']
            
            print(f"[{self.processed_count}/{self.total_schools}] {school_name} (Postal: {postal_code})")
            
            # Skip if postal code is invalid
            if not postal_code or postal_code == 'nan' or len(postal_code) != 6:
                print(f"    Skipping - Invalid postal code: {postal_code}")
                df.at[index, 'geo_lookup_status'] = 'Invalid postal code'
                self.failure_count += 1
                continue
            
            # Search for geo information
            api_response = self.search_postal_code(postal_code)
            
            if api_response and api_response.get('found', 0) > 0:
                # Extract coordinates
                latitude, longitude = self.extract_coordinates(api_response)
                
                if latitude and longitude:
                    df.at[index, 'latitude'] = latitude
                    df.at[index, 'longitude'] = longitude
                    df.at[index, 'geo_lookup_status'] = 'Success'
                    
                    # Store the address from API response
                    if api_response['results']:
                        address = api_response['results'][0].get('ADDRESS', '')
                        df.at[index, 'geo_address'] = address
                    
                    print(f"    ✓ Found coordinates: {latitude}, {longitude}")
                    self.success_count += 1
                else:
                    print(f"    ✗ No valid coordinates found")
                    df.at[index, 'geo_lookup_status'] = 'No coordinates'
                    self.failure_count += 1
            else:
                print(f"    ✗ No results found")
                df.at[index, 'geo_lookup_status'] = 'No results'
                self.failure_count += 1
            
            # Rate limiting - be respectful to the API
            time.sleep(0.5)
            
            # Progress update every 50 schools
            if self.processed_count % 50 == 0:
                print(f"\n--- Progress Update ---")
                print(f"Processed: {self.processed_count}/{self.total_schools}")
                print(f"Success: {self.success_count}")
                print(f"Failed: {self.failure_count}")
                print("---\n")
        
        # Save the results
        print(f"\nSaving results to {output_file}...")
        try:
            df.to_csv(output_file, index=False)
            print(f"✓ Results saved successfully!")
        except Exception as e:
            print(f"✗ Error saving results: {e}")
            return {"error": f"Failed to save results: {e}"}
        
        # Return statistics
        stats = {
            "total_schools": self.total_schools,
            "processed": self.processed_count,
            "successful": self.success_count,
            "failed": self.failure_count,
            "success_rate": (self.success_count / self.total_schools * 100) if self.total_schools > 0 else 0
        }
        
        return stats
    
    def print_summary(self, stats: Dict):
        """
        Print processing summary
        
        Args:
            stats (Dict): Processing statistics
        """
        print("\n" + "=" * 60)
        print("PROCESSING SUMMARY")
        print("=" * 60)
        print(f"Total schools processed: {stats['total_schools']}")
        print(f"Successfully found geo info: {stats['successful']}")
        print(f"Failed to get geo info: {stats['failed']}")
        print(f"Success rate: {stats['success_rate']:.1f}%")
        print("=" * 60)

def main():
    """
    Main function to process schools geo lookup
    """
    print("Singapore Schools Geo Information Lookup")
    print("=" * 50)
    
    # File paths
    input_file = "/Users/longsheng/Downloads/20 MINS CITY /Education/Generalinformationofschools.csv"
    output_file = "/Users/longsheng/Downloads/20 MINS CITY /schools_with_geo_info.csv"
    
    # Initialize the lookup
    lookup = SchoolsGeoLookup(api_token=None)  # Add your token here if available
    
    # Process schools
    stats = lookup.process_schools(input_file, output_file)
    
    if "error" in stats:
        print(f"Error: {stats['error']}")
        sys.exit(1)
    
    # Print summary
    lookup.print_summary(stats)
    
    print(f"\nOutput file: {output_file}")
    print("The new CSV file contains all original columns plus:")
    print("- latitude: Latitude coordinate")
    print("- longitude: Longitude coordinate") 
    print("- geo_lookup_status: Status of geo lookup")
    print("- geo_address: Address found by OneMap API")

if __name__ == "__main__":
    main()
