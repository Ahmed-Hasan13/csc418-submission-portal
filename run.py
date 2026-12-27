"""Start the portal.

Environment variables:
    DATA_DIR  directory that holds submissions.json   (default: ./data)
    PORT      port to listen on                       (default: 5000)
    HOST      address to bind                         (default: 0.0.0.0)
"""
import os

from waitress import serve

from portal import create_app

app = create_app()

if __name__ == "__main__":
    host = os.environ.get("HOST", "0.0.0.0")
    port = int(os.environ.get("PORT", 5000))
    print(f"Portal listening on http://{host}:{port} (data: {app.config['DATA_DIR']})", flush=True)
    serve(app, host=host, port=port)
