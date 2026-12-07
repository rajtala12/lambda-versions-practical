def lambda_handler(event, context):
    return {"service": "inventory", "version": context.function_version, "release": "v2"}
