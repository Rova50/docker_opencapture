# Utiliser debian 12 comme image de base
FROM debian:12

# Forcer le mode non interactif pour éviter les erreurs de frontend de debconf
ENV DEBIAN_FRONTEND=noninteractive

# Mise à jour du système et installation des dépendances principales
RUN apt-get update && apt-get install -y --no-install-recommends \
    apt-utils sudo cron apache2 python3 libpq-dev pkg-config zbar-tools \
    imagemagick python3-venv python3-zbar poppler-utils libcairo2-dev \
    tesseract-ocr python3-skimage python3-chardet rabbitmq-server \
    libgl1-mesa-glx libtesseract-dev libleptonica-dev tesseract-ocr-fra \
    tesseract-ocr-eng python3-pyinotify autopostgresqlbackup \
    libapache2-mod-wsgi-py3 postgresql postgresql-contrib git crudini \
    supervisor curl wget unzip \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Installer PHP et ses extensions nécessaires
RUN apt-get update && apt-get install -y --no-install-recommends \
    libapache2-mod-php php-cli php-common php-mbstring php-xml php-mysql \
    php-curl php-zip postgresql-client \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Installer pip pour Python 3
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3-pip \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

# Copier le fichier requirements.txt
COPY install/pip-requirements.txt /etc/pip-requirements.txt

# Installer les dépendances Python à partir de requirements.txt
# RUN pip install --no-cache-dir --upgrade pip --break-system-packages && \
#     pip install --no-cache-dir -r /etc/pip-requirements.txt --break-system-packages

# Créer un utilisateur
RUN useradd -m -s /bin/bash edissyum && \
    echo "edissyum ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Créer un environnement virtuel et installer les dépendances Python
RUN python3 -m venv /home/root/python-venv/opencapture/ && \
    /home/root/python-venv/opencapture/bin/pip install --upgrade pip && \
    /home/root/python-venv/opencapture/bin/pip install --no-cache-dir wheel setuptools && \
    /home/root/python-venv/opencapture/bin/pip install --no-cache-dir -r /etc/pip-requirements.txt

# Ajouter l'environnement virtuel au PATH
ENV PATH="/home/root/python-venv/opencapture/bin:$PATH"

# Assurez-vous que nltk est installé dans l'environnement virtuel
RUN /home/root/python-venv/opencapture/bin/pip install nltk

# Télécharger les ressources NLTK nécessaires
RUN python3 -c "import nltk; \
    nltk.download('punkt', download_dir='/opt/venv/share/nltk_data/'); \
    nltk.download('stopwords', download_dir='/opt/venv/share/nltk_data/'); \
    nltk.download('punkt_tab', download_dir='/opt/venv/share/nltk_data/');"

# Créer un utilisateur
RUN useradd -m -s /bin/bash opencapture && \
    echo "opencapture ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Configurer Supervisor
RUN mkdir -p /var/log/supervisor /etc/supervisor/conf.d
COPY supervisor/supervisord.conf /etc/supervisor/supervisord.conf


# Copier et ajuster les permissions des répertoires requis
RUN mkdir -p /var/www/html/opencapture/ && \
    chown -R root:www-data /var/www/html/opencapture/

# Creation dossier log
RUN mkdir /var/log/watcher

# Configurer Apache pour PHP et activer les modules nécessaires
RUN a2enmod php8.2 wsgi headers && a2enmod rewrite headers ssl

# Copier la configuration spécifique d'Apache
COPY apache/opencapture.conf /etc/apache2/sites-available/opencapture.conf

# Activer le site et désactiver le site par défaut
RUN a2ensite opencapture.conf && a2dissite 000-default.conf

RUN /home/root/python-venv/opencapture/bin/pip install --no-cache-dir debugpy

# Exposer les ports pour l'application
EXPOSE 80 5432 443 5678

# Nettoyage pour réduire la taille de l'image
RUN rm -rf /var/lib/apt/lists/* /tmp/* /var/tmp/*

# Pour changer les fichier CRLF to LF
RUN apt-get update && apt-get install -y dos2unix  nodejs npm

RUN /home/root/python-venv/opencapture/bin/pip install --no-cache-dir pillow-heif img2pdf

# Commande pour démarrer Supervisor et gérer les services
CMD ["/usr/bin/supervisord", "-n", "-c", "/etc/supervisor/supervisord.conf"]
