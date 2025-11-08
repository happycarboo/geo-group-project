#!/usr/bin/env python3
"""
Singapore Supermarkets Geo Information Lookup
This script processes all supermarkets from ListingofSupermarkets.csv and adds 
latitude and longitude information using the OneMap API.
"""

import pandas as pd
import requests
import json
import time
import re
from typing import Dict, List, Optional, Tuple
import sys

class SupermarketsGeoLookup:
    def __init__(self, api_token: str = None):
        """
        Initialize the supermarkets geo lookup
        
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
        self.total_supermarkets = 0
    
    def extract_postal_code(self, address: str) -> Optional[str]:
        """
        Extract postal code from address string
        Expected format: "S(760845)" or similar
        
        Args:
            address (str): Full address string
            
        Returns:
            str: Extracted postal code (6 digits) or None
        """
        if not address or pd.isna(address):
            return None
        
        # Look for pattern S(######) where # is a digit
        # Also handle cases like "S(760845)" or "S760845"
        patterns = [
            r'S\((\d{6})\)',  # S(123456)
            r'S(\d{6})',      # S123456
            r'\((\d{6})\)',   # (123456) - just in case
        ]
        
        for pattern in patterns:
            match = re.search(pattern, str(address))
            if match:
                postal_code = match.group(1)
                if len(postal_code) == 6:
                    return postal_code
        
        return None
    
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
    
    def process_supermarkets(self, input_file: str, output_file: str) -> Dict:
        """
        Process all supermarkets and add geo information
        
        Args:
            input_file (str): Path to input CSV file
            output_file (str): Path to output CSV file
            
        Returns:
            Dict: Processing statistics
        """
        print("Loading supermarkets data...")
        
        # Load the supermarkets data
        try:
            df = pd.read_csv(input_file)
            self.total_supermarkets = len(df)
            print(f"Loaded {self.total_supermarkets} supermarkets from {input_file}")
        except Exception as e:
            print(f"Error loading CSV file: {e}")
            return {"error": str(e)}
        
        # Add new columns for geo information
        df['latitude'] = None
        df['longitude'] = None
        df['geo_lookup_status'] = 'Not processed'
        df['geo_address'] = ''
        df['postal_code'] = ''  # Store extracted postal code
        
        print(f"\nStarting geo lookup for {self.total_supermarkets} supermarkets...")
        print("=" * 60)
        
        # Process each supermarket
        for index, row in df.iterrows():
            self.processed_count += 1
            premise_address = str(row['premise_address']) if pd.notna(row['premise_address']) else ''
            business_name = row['business_name'] if pd.notna(row['business_name']) else 'Unknown'
            
            print(f"[{self.processed_count}/{self.total_supermarkets}] {business_name}")
            
            # Extract postal code from address
            postal_code = self.extract_postal_code(premise_address)
            
            if not postal_code:
                print(f"    Skipping - Could not extract postal code from: {premise_address[:50]}...")
                df.at[index, 'geo_lookup_status'] = 'Postal code not found'
                df.at[index, 'postal_code'] = ''
                self.failure_count += 1
                continue
            
            df.at[index, 'postal_code'] = postal_code
            print(f"    Extracted postal code: {postal_code}")
            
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
            
            # Progress update every 50 supermarkets
            if self.processed_count % 50 == 0:
                print(f"\n--- Progress Update ---")
                print(f"Processed: {self.processed_count}/{self.total_supermarkets}")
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
            "total_supermarkets": self.total_supermarkets,
            "processed": self.processed_count,
            "successful": self.success_count,
            "failed": self.failure_count,
            "success_rate": (self.success_count / self.total_supermarkets * 100) if self.total_supermarkets > 0 else 0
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
        print(f"Total supermarkets processed: {stats['total_supermarkets']}")
        print(f"Successfully found geo info: {stats['successful']}")
        print(f"Failed to get geo info: {stats['failed']}")
        print(f"Success rate: {stats['success_rate']:.1f}%")
        print("=" * 60)

def main():
    """
    Main function to process supermarkets geo lookup
    """
    print("Singapore Supermarkets Geo Information Lookup")
    print("=" * 50)
    
    # File paths
    input_file = "/Users/longsheng/Downloads/20 MINS CITY /Retail/ListingofSupermarkets.csv"
    output_file = "/Users/longsheng/Downloads/20 MINS CITY /Retail/ListingofSupermarkets_with_geo.csv"
    
    # Initialize the lookup
    lookup = SupermarketsGeoLookup(api_token=None)  # Add your token here if available
    
    # Process supermarkets
    stats = lookup.process_supermarkets(input_file, output_file)
    
    if "error" in stats:
        print(f"Error: {stats['error']}")
        sys.exit(1)
    
    # Print summary
    lookup.print_summary(stats)
    
    print(f"\nOutput file: {output_file}")
    print("The new CSV file contains all original columns plus:")
    print("- postal_code: Extracted postal code")
    print("- latitude: Latitude coordinate")
    print("- longitude: Longitude coordinate") 
    print("- geo_lookup_status: Status of geo lookup")
    print("- geo_address: Address found by OneMap API")

if __name__ == "__main__":
    main()





