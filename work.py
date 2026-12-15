import kagglehub

# Downloads the latest version of the dataset to your local cache
path = kagglehub.dataset_download("kartik2112/fraud-detection")
print("Dataset downloaded to:", path)