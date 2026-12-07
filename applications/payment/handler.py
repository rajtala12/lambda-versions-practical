def lambda_handler(event, context):
    return {"service": "payment", "version": context.function_version, "release": "v2"}
