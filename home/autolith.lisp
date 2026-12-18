;;;; Autolith init.lisp, managed by home-manager (home/autolith.nix)

;;; Claude subscription through the local CLIProxyAPI service (nixos/cliproxyapi.nix).
;;; Select a model with (models :provider "cliproxyapi") then (model "cliproxyapi/<id>").
(let ((key-file #p"/var/lib/cliproxyapi-key/api-key"))
  (when (probe-file key-file)
    (setf (uiop:getenv "CLIPROXYAPI_API_KEY") (uiop:read-file-line key-file))))

(register-openai-compatible-provider
 :name                         "cliproxyapi"
 :description                  "Claude subscription via local CLIProxyAPI"
 :endpoint                     "http://127.0.0.1:8317/v1/chat/completions"
 :models-endpoint              "http://127.0.0.1:8317/v1/models"
 :api-key-environment-variable "CLIPROXYAPI_API_KEY")
