                                                                    # SFTP Server Setup on Ubuntu
   
## 1. Create SFTP User

```bash
sudo adduser sftpuser
```

Set the password when prompted.

If the user already exists, change the password:

```bash
sudo passwd sftpuser
```

Verify the user:

```bash
id sftpuser
sudo passwd -S sftpuser
```

## 2. Create SFTP Directory

Create the directory structure:

```bash
sudo mkdir -p /srv/sftp/sftpuser/uploads
```

## 3. Set Directory Permissions

The chroot directory and its parent directories must be owned by root.

```bash
sudo chown root:root /srv/sftp
sudo chmod 755 /srv/sftp

sudo chown root:root /srv/sftp/sftpuser
sudo chmod 755 /srv/sftp/sftpuser
```

Give ownership of the upload directory to the SFTP user:

```bash
sudo chown sftpuser:sftpuser /srv/sftp/sftpuser/uploads
sudo chmod 755 /srv/sftp/sftpuser/uploads
```

Verify permissions:

```bash
sudo namei -l /srv/sftp/sftpuser/uploads
```

Expected directory structure:

```text
/srv                         root:root
/srv/sftp                    root:root
/srv/sftp/sftpuser           root:root
/srv/sftp/sftpuser/uploads   sftpuser:sftpuser
```

## 4. Configure SSH

Edit the SSH server configuration:

```bash
sudo nano /etc/ssh/sshd_config
```

Add the following configuration at the end:

```sshconfig
Match User sftpuser
    PasswordAuthentication yes
    ChrootDirectory /srv/sftp/sftpuser
    ForceCommand internal-sftp -d /uploads
    AllowTcpForwarding no
    X11Forwarding no
```

## 5. Validate SSH Configuration

Check the SSH configuration syntax:

```bash
sudo sshd -t
```

Check effective settings:

```bash
sudo sshd -T -C user=sftpuser,host=localhost,addr=127.0.0.1 | grep -iE 'passwordauthentication|chrootdirectory|forcecommand'
```

Reload SSH:

```bash
sudo systemctl reload ssh
```

**Note:** Keep your existing SSH session open until you verify a new connection.

## 6. Connect to SFTP Server

From the client machine:

```bash
sftp sftpuser@SERVER_IP
```

Enter the password when prompted.

Check the remote directory:

```sftp
pwd
ls
```

Expected working directory:

```text
/uploads
```

## 7. Test File Upload and Download

Create a test file on the client machine:

```bash
echo "SFTP Test File" > test.txt
```

Connect to the SFTP server:

```bash
sftp sftpuser@SERVER_IP
```

Run these commands inside SFTP:

```sftp
put test.txt
ls
get test.txt
rm test.txt
exit
```

## 8. Troubleshooting Commands

Check directory permissions:

```bash
sudo namei -l /srv/sftp/sftpuser/uploads
```

Check SSH configuration:

```bash
sudo sshd -t
```

Check SFTP user:

```bash
id sftpuser
sudo passwd -S sftpuser
```

Check SSH logs:

```bash
sudo journalctl -u ssh -n 80 --no-pager
sudo tail -n 50 /var/log/auth.log
```

## Important Notes

- The chroot directory and all parent directories must be owned by `root:root`.
- The upload directory must be owned by the SFTP user.
- The SFTP user is restricted to the configured chroot directory.
- The user starts inside `/uploads`.
- Do not change ownership of shared application directories such as `/mnt/data` to configure SFTP.
- Use a dedicated directory such as `/srv/sftp` for SFTP users.
