"""
Bootstrap script for downloading and installing course resources.

Downloads the repository archive once and installs the requested resources
(TDs, exams, etc.) into their corresponding local directories.

Each resource is identified by a category and an identifier:
    - td-01      -> td/01/
    - td-02      -> td/02/
    - exam-cc1   -> exam/cc1/
    - exam-cc2   -> exam/cc2/

Existing resources are handled interactively (keep existing files / replace / rename).

The --force-keep option automatically preserves existing resources
without prompting the user.

Usage:
    python bootstrap.py td-01
    python bootstrap.py td-01 td-02 td-03
    python bootstrap.py exam-cc1 td-02
    python bootstrap.py td-01 exam-cc2 --force-keep

Configuration:
    REPO_URL: URL of the remote repository ZIP archive.
    CONDA_ENV: Name of the required Conda environment.
"""

import argparse
import io
import os
import re
import sys
import urllib.request
import zipfile

from pathlib import PurePosixPath
from send2trash import send2trash

# ---------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------

CONDA_ENV = "intro-python-feg-l3"
REPO_URL = (
    "https://github.com/thomaslvz/intro-python-student/archive/refs/heads/main.zip"
)


# ---------------------------------------------------------------------
# Utilities
# ---------------------------------------------------------------------


def error(message):
    print(f"Erreur : {message}")
    sys.exit(1)


def download_repository():
    """Download the repository archive."""
    print("Téléchargement du dépôt...")

    try:
        with urllib.request.urlopen(REPO_URL) as response:
            return response.read()
    except Exception as exc:
        error(f"échec du téléchargement : {exc}")


def extract_files(data, source):
    """Extract files from a repository subdirectory."""

    try:
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            names = archive.namelist()
            roots = [name.split("/")[0] for name in names if name.strip("/")]

            if not roots:
                error("le dépôt distant est vide.")

            prefix = f"{roots[0]}/{source}/"
            files = {}

            for name in names:
                if not name.startswith(prefix) or name.endswith("/"):
                    continue

                relative = name[len(prefix) :]
                relative_path = PurePosixPath(relative)

                # Reject unsafe archive paths.
                if (
                    relative_path.is_absolute()
                    or ".." in relative_path.parts
                    or not relative_path.parts
                ):
                    error(f"chemin invalide dans le dépôt : {name}")

                with archive.open(name) as source_file:
                    files[relative] = source_file.read()

            if not files:
                error(f"aucun fichier trouvé dans '{source}'.")

            return files

    except zipfile.BadZipFile:
        error("le fichier téléchargé n'est pas une archive ZIP valide.")


# ---------------------------------------------------------------------
# Conflict management
# ---------------------------------------------------------------------


def choose_existing_folder_action(destination):
    """Ask what to do with an existing resource."""

    print()
    print(f"Le dossier '{destination}' existe déjà.")
    print()
    print("- Appuyez sur Entrée pour ne toucher à rien.")
    print("- Tapez 'remplacer' pour supprimer le dossier existant.")
    print("- Tapez 'renommer' pour conserver les fichiers locaux.")
    print()
    print("Attention : remplacer peut entraîner une perte de travail.")
    print()

    while True:
        answer = input("Votre choix [Entrée/remplacer/renommer] : ")
        answer = answer.strip().lower()

        if answer == "":
            return "keep"

        if answer in ("remplacer", "renommer"):
            return answer

        print("Choix invalide.")


def unique_backup_path(path):
    """Return a backup filename that does not already exist."""

    directory = os.path.dirname(path)
    filename = os.path.basename(path)
    stem, extension = os.path.splitext(filename)

    candidate = os.path.join(
        directory,
        f"{stem}-my-file{extension}",
    )

    counter = 2

    while os.path.lexists(candidate):
        candidate = os.path.join(
            directory,
            f"{stem}-my-file-{counter}{extension}",
        )
        counter += 1

    return candidate


# ---------------------------------------------------------------------
# Installation
# ---------------------------------------------------------------------


def install_files(destination, files, action):
    """Install files while handling local conflicts."""

    if action == "remplacer" and os.path.exists(destination):
        print("Suppression du dossier existant...")
        send2trash(destination)

    os.makedirs(destination, exist_ok=True)

    for relative, content in files.items():
        path = os.path.join(
            destination,
            *PurePosixPath(relative).parts,
        )

        os.makedirs(os.path.dirname(path), exist_ok=True)

        if os.path.lexists(path):
            if action == "renommer":
                if not os.path.isfile(path):
                    error(
                        f"impossible de remplacer '{path}' : "
                        "un dossier ou un lien existe à cet emplacement."
                    )

                backup = unique_backup_path(path)
                os.rename(path, backup)

                print(f"Fichier local conservé : {os.path.relpath(backup)}")

            else:
                error(f"le fichier '{path}' existe déjà. Aucun fichier ne sera écrasé.")

        with open(path, "wb") as target:
            target.write(content)


def copy_resource(category, identifier, data, force_keep=False):
    """Install a resource (TD, exam, etc.)."""

    source = f"{category}/{identifier}"
    destination = source

    print()
    print("=" * 60)
    print(f"Installation : {source}")
    print("=" * 60)

    # Handle existing resources.
    if os.path.exists(destination):
        if force_keep:
            print(f"Ressource conservée : {destination}")
            return

        action = choose_existing_folder_action(destination)

        if action == "keep":
            print("Aucun fichier modifié.")
            return

    else:
        action = "install"

    # Extract files from the repository.
    files = extract_files(data, source)

    # Install files.
    try:
        install_files(destination, files, action)
    except OSError as exc:
        error(f"problème lors de l'installation : {exc}")

    print(f"Ressource installée : {destination}")


# ---------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------


def main(resources, force_keep=False):
    # Check working directory.
    if os.path.basename(os.getcwd()) != "intro-python":
        error("ce script doit être lancé depuis le dossier 'intro-python'.")

    # Check Conda environment.
    if os.environ.get("CONDA_DEFAULT_ENV") != CONDA_ENV:
        error(f"l'environnement Conda '{CONDA_ENV}' n'est pas actif.")

    # Download repository only once.
    data = download_repository()

    # Install requested resources.
    for resource in resources:
        category, identifier = resource.split("-", 1)

        copy_resource(
            category,
            identifier,
            data,
            force_keep=force_keep,
        )

    print()
    print("Toutes les ressources ont été copiées.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Télécharge et installe les ressources du cours."
    )

    parser.add_argument(
        "resources",
        nargs="+",
        help="Ressources à installer (exemple : td-01 exam-cc1).",
    )

    parser.add_argument(
        "--force-keep",
        action="store_true",
        help="Conserver automatiquement les ressources existantes.",
    )

    args = parser.parse_args()

    # Validate resource identifiers.
    for resource in args.resources:
        if not re.fullmatch(
            r"(td-[a-zA-Z0-9]{2}|exam-cc[0-9]+)",
            resource,
        ):
            parser.error(f"ressource invalide : {resource}")

    # Normalize identifiers.
    resources = [resource.lower() for resource in args.resources]

    main(resources, force_keep=args.force_keep)
