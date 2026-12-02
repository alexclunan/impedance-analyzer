"""Lab desktop entry point. Power the instrument and open the application."""

import argparse
import sys
import tempfile
import threading
from pathlib import Path

from pyqtgraph.Qt import QtCore, QtWidgets

from iza_gui import theme
from iza_gui.app import DEFAULT_IP, MainWindow


HOST_IP = "192.168.0.200"


class BootImageServer:
    """Offer exactly one FIT image on the bench link while Linux is booting."""

    def __init__(self, image, log, host=HOST_IP, board=DEFAULT_IP, port=69):
        from tftpy import TftpServer

        self.image = image
        self.board = board
        self.log = log
        self.root = tempfile.TemporaryDirectory(prefix="iza-tftp-")
        self.server = TftpServer(self.root.name, dyn_file_func=self.open_image,
                                 upload_open=lambda path, context: None, flock=False)
        self.thread = threading.Thread(target=self._serve, args=(host, port), daemon=True)

    def open_image(self, name, raddress, rport):
        if name == "image.ub" and raddress == self.board:
            self.log("ok", "Board requested image.ub over Ethernet")
            return self.image.open("rb")
        return None

    def _serve(self, host, port):
        try:
            self.server.listen(host, port, timeout=1)
        except Exception as exc:
            self.log("err", f"Ethernet image service on {host}:{port} failed: {exc}. "
                     "Check the wired PC address and whether another TFTP server is open.")
        finally:
            if self.server.sock is not None:
                self.server.sock.close()
            self.root.cleanup()

    def stop(self):
        self.server.stop(now=True)


class BenchStartup(QtCore.QObject):
    """Run initialization once, on the first successful control poll."""

    def __init__(self, window, image, board=DEFAULT_IP):
        super().__init__(window)
        self.window = window
        self.image = image
        self.board = board
        self.image_server = None
        self.waiting = True
        window.client.status.connect(self.on_status)
        window.client.connected.connect(self.on_connection)
        window.control.btn_reset.clicked.connect(self.cancel)
        window.control.btn_init.clicked.connect(self.cancel)

    def start(self):
        self.window.ip_edit.setText(self.board)
        if self.image.is_file():
            try:
                self.image_server = BootImageServer(self.image, self.window.client.log.emit,
                                                    board=self.board)
                self.image_server.thread.start()
            except (ImportError, OSError) as exc:
                self.window.client.log.emit("err", f"Ethernet image service unavailable: {exc}")
        self.window._connect()
        if self.window.client.is_connected():
            self.window.statusBar().showMessage(f"Waiting for the instrument at {self.board}…")
        else:
            self.cancel()

    def cancel(self):
        self.waiting = False

    def stop(self):
        self.cancel()
        if self.image_server:
            self.image_server.stop()

    def on_connection(self, connected):
        self.waiting = connected

    def on_status(self, regs):
        if self.waiting and regs:
            self.cancel()
            self.window.control.prepare_instrument()


def main():
    parser = argparse.ArgumentParser(description="Connect to the impedance analyzer on startup.")
    parser.add_argument("--board", default=DEFAULT_IP, help="instrument IPv4 address")
    options = parser.parse_args()
    app = QtWidgets.QApplication(sys.argv)
    app.setApplicationName("iza")
    theme.apply(app)
    window = MainWindow()
    window.resize(1300, 820)
    directory = Path(sys.executable if getattr(sys, "frozen", False) else __file__).parent
    startup = BenchStartup(window, directory / "boot-image" / "image.ub", options.board)
    app.aboutToQuit.connect(startup.stop)
    window.show()
    QtCore.QTimer.singleShot(0, startup.start)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
