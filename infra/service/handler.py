def lambda_handler(event, context):
    return {"service": context.function_name, "version": context.function_version, "release": "v1"}
