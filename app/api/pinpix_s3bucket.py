import boto3
import botocore
import os
import uuid

# * AWS Upload env
s3 = boto3.client(
   "s3",
   aws_access_key_id=os.environ.get("S3_KEY"),
   aws_secret_access_key=os.environ.get("S3_SECRET"),
   region_name="us-east-1"
)

ALLOWED_EXTENSIONS = {"pdf", "png", "jpg", "jpeg", "gif"}

def allowed_file(filename):
    return "." in filename and \
           filename.rsplit(".", 1)[1].lower() in ALLOWED_EXTENSIONS

# * Unique Filename Helper Function
def get_unique_filename(filename):
    ext = filename.rsplit(".", 1)[1].lower()
    unique_filename = uuid.uuid4().hex
    return f"{unique_filename}.{ext}"

# * Upload File Helper Function
BUCKET_NAME = os.environ.get("S3_BUCKET")
S3_LOCATION = f"https://{BUCKET_NAME}.s3.us-east-1.amazonaws.com/"
KEY_PREFIX = "uploads/"

# Bucket has ACLs disabled (bucket-owner-enforced), so no ACL is passed
def upload_file_to_s3(file):
    key = f"{KEY_PREFIX}{file.filename}"
    try:
        s3.upload_fileobj(
            file,
            BUCKET_NAME,
            key,
            ExtraArgs={
                "ContentType": file.content_type
            }
        )
    except Exception as e:
        # in case the your s3 upload fails
        return {"errors": str(e)}

    return {"url": f"{S3_LOCATION}{key}"}

# * Remove File Helper Function
def remove_file_from_s3(image_url):
    # AWS needs the object key, not the URL: take the filename from the
    # URL and re-add the uploads/ prefix (assumes a URL made by upload_file_to_s3)
    key = KEY_PREFIX + image_url.rsplit("/", 1)[1]
    try:
        s3.delete_object(
        Bucket=BUCKET_NAME,
        Key=key
        )
    except Exception as e:
        return { "errors": str(e) }
    return True
