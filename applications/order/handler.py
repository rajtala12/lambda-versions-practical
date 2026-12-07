def lambda_handler(event, context):
    return {"service": "order", "version": context.function_version, "release": "v2"}
