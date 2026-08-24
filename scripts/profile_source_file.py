import pandas as pd
import os

# Define paths relative to the project root
INPUT_FILE = "data/incoming/crm_sales_flat.csv"
OUTPUT_DIR = "data/output/"
OUTPUT_FILE = os.path.join(OUTPUT_DIR, "profiling_results.txt")

def profile_data(file_path):
    print(f"--- Starting Data Profiling for {file_path} ---")

    # 1. Read the CSV
    try:
        # We know from the intake it's comma-delimited with a header
        df = pd.read_csv(file_path)
        print("File loaded successfully.\n")
    except Exception as e:
        print(f"Error loading file: {e}")
        return

    # Ensure output directory exists
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    
    # Open output file to save results
    with open(OUTPUT_FILE, "w") as f:
        # 2. Shape
        shape_info = f"Shape of the dataset: {df.shape[0]} rows, {df.shape[1]} columns\n"
        print(shape_info)
        f.write(shape_info + "\n")

        # 3. Columns
        cols_info = f"Columns:\n{list(df.columns)}\n"
        print(cols_info)
        f.write(cols_info + "\n")

        # 4. Missing Values
        missing_info = "Missing Values per Column:\n" + df.isnull().sum().to_string() + "\n"
        print(missing_info)
        f.write(missing_info + "\n")

        # 5. Unique Values
        unique_info = "Unique Values per Column:\n" + df.nunique().to_string() + "\n"
        print(unique_info)
        f.write(unique_info + "\n")

        # 6. Duplicates
        duplicates = df.duplicated().sum()
        dup_info = f"Number of exact duplicate rows: {duplicates}\n"
        print(dup_info)
        f.write(dup_info + "\n")

    print(f"--- Profiling complete. Results saved to {OUTPUT_FILE} ---")

if __name__ == "__main__":
    profile_data(INPUT_FILE)