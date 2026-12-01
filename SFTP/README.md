SFTP User Setup on Ubuntu
This guide creates an SFTP-only user named sftpuser, restricts the user to a dedicated directory, and allows file operations inside /uploads.
1. Create the SFTP user
Run on the Ubuntu server:
sudo adduser sftpuserchange 
Follow the prompts to set the password and user details.

If the user already exists, do not run adduser again. Set or the password with:
sudo passwd sftpuser
Check the account:
id sftpuser
getent passwd sftpuser
sudo passwd -S sftpuser
2. Create the SFTP directory structure
We use /srv/sftp/sftpuser as the chroot directory and /uploads as the writable directory inside it.
sudo mkdir -p /srv/sftp/sftpuser/uploads

# Chroot path must be owned by root
sudo chown root:root /srv/sftp
sudo chmod 755 /srv/sftp

sudo chown root:root /srv/sftp/sftpuser
sudo chmod 755 /srv/sftp/sftpuser

# SFTP user can write inside uploads
sudo chown sftpuser:sftpuser /srv/sftp/sftpuser/uploads
sudo chmod 755 /srv/sftp/sftpuser/uploads
Check ownership and permissions:
sudo namei -l /srv/sftp/sftpuser/uploads
Expected structure:
/srv                         root:root
/srv/sftp                    root:root
/srv/sftp/sftpuser            root:root
/srv/sftp/sftpuser/uploads    sftpuser:sftpuser
Important: The chroot directory and every parent directory in its path must be owned by root and must not be writable by group or others. The SFTP user's writable directory must be inside the chroot.
3. Configure SSH
Edit the SSH server configuration file:
sudo nano /etc/ssh/sshd_config
Add this block at the end of the file:
Match User sftpuser
    PasswordAuthentication yes
    ChrootDirectory /srv/sftp/sftpuser
    ForceCommand internal-sftp -d /uploads
    AllowTcpForwarding no
    X11Forwarding no
Save and exit.
- Match User sftpuser: applies these settings to this user.
- PasswordAuthentication yes: enables password login for this user.
- ChrootDirectory: restricts the SFTP session to this directory.
- ForceCommand internal-sftp -d /uploads: forces SFTP and starts in /uploads.
- AllowTcpForwarding no and X11Forwarding no: disable these SSH features for this user.
Use /etc/ssh/sshd_config (server configuration), not /etc/ssh/ssh_config (client configuration).
4. Validate and reload SSH
First validate the configuration:
sudo sshd -t
No output means the syntax check passed.

Check the effective settings:
sudo sshd -T -C user=sftpuser,host=localhost,addr=127.0.0.1 \
  | grep -iE 'passwordauthentication|chrootdirectory|forcecommand'
Expected values include:
passwordauthentication yes
chrootdirectory /srv/sftp/sftpuser
forcecommand internal-sftp -d /uploads
Keep your current administrative SSH session open. Then reload SSH:
sudo systemctl reload ssh
5. Connect from the client
Run this from your client machine, replacing the IP with your server's IP:
sftp sftpuser@SERVER_IP
Enter the sftpuser password when prompted.

Check the remote directory:
pwd
Expected:
Remote working directory: /uploads
6. Test file upload and download
On the client shell (outside the SFTP prompt), create a test file:
echo "SFTP test file" > test.txt
Connect to the server:
sftp sftpuser@SERVER_IP
Inside the SFTP prompt, test:
pwd
ls
put test.txt
ls
get test.txt downloaded-test.txt
rm test.txt
ls
exit
If put test.txt reports No such file or directory, check the local file from inside SFTP using:
lpwd
lls
put requires the source file to exist in the client's current local directory.
7. Useful troubleshooting commands
Run on the server:
# Check directory ownership and permissions
sudo namei -l /srv/sftp/sftpuser/uploads

# Check SSH configuration syntax
sudo sshd -t

# Check account
id sftpuser
sudo passwd -S sftpuser

# Check SSH logs after a failed login
sudo journalctl -u ssh -n 80 --no-pager
sudo tail -n 50 /var/log/auth.log
For detailed client-side connection information, run on the client:
sftp -vvv sftpuser@SERVER_IP
Important notes
- The SFTP user is restricted to /srv/sftp/sftpuser; inside SFTP this appears as /.
- The user starts in /uploads.
- The user can write only where Linux filesystem permissions allow it.
- Do not change ownership of a shared directory such as /mnt/data just to use it as a chroot. Use a dedicated SFTP directory instead.
- Do not close your existing administrator SSH session until a new connection has been tested successfully.
