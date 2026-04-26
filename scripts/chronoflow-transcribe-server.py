#!/usr/bin/env python3
import argparse
import cgi
import json
import os
import pathlib
import shutil
import subprocess
import tempfile
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


def load_gateway_token() -> str:
    config_path = pathlib.Path.home() / ".openclaw" / "openclaw.json"
    if not config_path.exists():
        return ""
    try:
        return json.loads(config_path.read_text()).get("gateway", {}).get("auth", {}).get("token", "")
    except Exception:
        return ""


class TranscribeHandler(BaseHTTPRequestHandler):
    server_version = "ChronoFlowTranscribe/0.1"

    def do_GET(self):
        if self.path != "/health":
            self.send_error(404, "Not Found")
            return
        self.respond_json(
            200,
            {
                "ok": True,
                "engine": self.server.engine_name,
                "modelPath": str(self.server.model_path),
            },
        )

    def do_POST(self):
        if self.path != "/transcribe":
            self.send_error(404, "Not Found")
            return
        if self.headers.get("Authorization", "") != f"Bearer {self.server.token}":
            self.respond_json(401, {"error": "unauthorized"})
            return

        content_type, pdict = cgi.parse_header(self.headers.get("Content-Type", ""))
        if content_type != "multipart/form-data":
            self.respond_json(400, {"error": "expected multipart/form-data"})
            return

        pdict["boundary"] = pdict["boundary"].encode("utf-8")
        pdict["CONTENT-LENGTH"] = int(self.headers.get("Content-Length", "0") or "0")
        form = cgi.FieldStorage(
            fp=self.rfile,
            headers=self.headers,
            environ={"REQUEST_METHOD": "POST"},
            keep_blank_values=True,
        )

        upload = form["file"] if "file" in form else None
        if upload is None or not getattr(upload, "file", None):
            self.respond_json(400, {"error": "missing file"})
            return

        language = form.getvalue("language", "auto")
        filename = pathlib.Path(upload.filename or "audio.m4a").name

        started_at = time.time()
        try:
            text = self.server.transcribe(upload.file.read(), filename, language)
        except subprocess.TimeoutExpired:
            self.respond_json(504, {"error": "transcription timeout"})
            return
        except Exception as exc:
            self.respond_json(500, {"error": str(exc)})
            return

        self.respond_json(
            200,
            {
                "text": text,
                "engine": self.server.engine_name,
                "elapsedSeconds": round(time.time() - started_at, 3),
            },
        )

    def log_message(self, format, *args):
        return

    def respond_json(self, status: int, payload: dict):
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


class TranscribeServer(ThreadingHTTPServer):
    def __init__(self, server_address, handler_class, token: str, model_path: pathlib.Path, whisper_bin: str, ffmpeg_bin: str):
        super().__init__(server_address, handler_class)
        self.token = token
        self.model_path = model_path
        self.whisper_bin = whisper_bin
        self.ffmpeg_bin = ffmpeg_bin
        self.engine_name = f"whisper:{model_path.name}"

    def transcribe(self, raw_bytes: bytes, filename: str, language: str) -> str:
        if not raw_bytes:
            raise RuntimeError("empty audio payload")

        if not self.model_path.exists():
            raise RuntimeError(f"missing model: {self.model_path}")

        with tempfile.TemporaryDirectory(prefix="chronoflow-transcribe-") as temp_dir:
            temp_path = pathlib.Path(temp_dir)
            input_path = temp_path / filename
            wav_path = temp_path / "normalized.wav"
            output_dir = temp_path / "whisper"
            output_dir.mkdir(parents=True, exist_ok=True)
            input_path.write_bytes(raw_bytes)

            subprocess.run(
                [
                    self.ffmpeg_bin,
                    "-y",
                    "-i",
                    str(input_path),
                    "-ar",
                    "16000",
                    "-ac",
                    "1",
                    str(wav_path),
                ],
                check=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=60,
            )

            command = [
                self.whisper_bin,
                "--model",
                self.model_path.stem,
                "--model_dir",
                str(self.model_path.parent),
                "--output_format",
                "txt",
                "--output_dir",
                str(output_dir),
                str(wav_path),
            ]
            if language and language != "auto":
                command.extend(["--language", language])

            env = os.environ.copy()
            ffmpeg_dir = str(pathlib.Path(self.ffmpeg_bin).parent)
            env["PATH"] = ffmpeg_dir + os.pathsep + env.get("PATH", "")

            completed = subprocess.run(
                command,
                check=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                timeout=120,
                env=env,
            )

            transcript_candidates = sorted(output_dir.glob("*.txt"))
            if not transcript_candidates:
                contents = [item.name for item in output_dir.iterdir()] if output_dir.exists() else []
                stderr = completed.stderr.decode("utf-8", "replace").strip()
                raise RuntimeError(f"whisper transcript missing (contents={contents}, stderr={stderr})")
            transcript_path = transcript_candidates[0]

            text = transcript_path.read_text().strip()
            if not text:
                raise RuntimeError("empty transcript")
            return text


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=18790)
    parser.add_argument("--model-path", default=str(pathlib.Path.home() / ".cache" / "whisper" / "base.pt"))
    parser.add_argument("--whisper-bin", default=shutil.which("whisper") or "/opt/homebrew/bin/whisper")
    parser.add_argument("--ffmpeg-bin", default=shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg")
    parser.add_argument("--token", default=os.environ.get("CHRONOFLOW_TRANSCRIBE_TOKEN", "") or load_gateway_token())
    return parser.parse_args()


def main():
    args = parse_args()
    if not args.token:
        raise SystemExit("missing token")

    server = TranscribeServer(
        (args.host, args.port),
        TranscribeHandler,
        token=args.token,
        model_path=pathlib.Path(args.model_path).expanduser(),
        whisper_bin=args.whisper_bin,
        ffmpeg_bin=args.ffmpeg_bin,
    )
    print(f"ChronoFlow transcribe server listening on http://{args.host}:{args.port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
