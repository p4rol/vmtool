# Writing

The rules for the text people read: the README, the manual, the help and the
messages. They are taken from ASD-STE100 (Simplified Technical English): its
writing rules, not its dictionary. In place of the dictionary, vmtool has
the glossary below. dhcptool, unboundtool and ntpgeo have the same rules.

The rules do not apply to the documents in `docs/`, code comments or names in
the code.

## The rules

- **One word, one meaning.** Each term in the [glossary](#glossary) has one
  meaning, and each meaning has one term. A new term goes into the glossary
  in the same change. A word that was given up goes into
  [Retired words](#retired-words).
- **Steps.** A numbered step gives one instruction, as a command, in at most
  20 words.
- **Sentences.** A sentence has at most 25 words. Split at "and", "so" or ";"
  when the parts are separate facts.
- **Nouns.** At most three nouns in a row.
- **Voice.** Say who does what: "vmtool keeps the file", not "the file is
  kept".
- **Spelling.** UK spelling in everything people read.

The manual has at most 2000 words of prose. It says how to use vmtool; how
the code works is in [development.md](development.md).

## Glossary

| Term         | Meaning                                                           |
|--------------|-------------------------------------------------------------------|
| VM           | A virtual machine under vmd.                                      |
| this machine | The machine that vmtool runs on, and that the VM will run on.    |
| ISO image    | An OpenBSD `installNN.iso`.                                       |
| disk         | The file that is the VM's disk.                                   |
| folder       | A directory.                                                      |
| console      | The VM's serial console, in this terminal.                        |
| suggestion   | The value in brackets, which Enter takes.                         |
| review       | The numbered list of all the values, before the commands.         |
| step         | One numbered part of the build: one or more commands.             |
| entry        | The `vm` block of one VM: in `/etc/vmtool/NAME.conf`, or in `/etc/vm.conf` itself. |
| entry file   | `/etc/vmtool/NAME.conf`, which has the entry of a VM that vmtool made or adopted. |
| copy, backup | `/etc/vm.conf` before a build, kept as `vm.conf.YYYY-MM-DD-HHMMSS.bak`. |
| private      | Of a network: vmd's own, behind this machine.                     |
| LAN          | The network on the cable of this machine. A VM joins it through the switch `lan`. |
| switch       | A `switch` block of `vm.conf`: vmd puts the VMs on it into a `veb(4)`. |
| netboot      | A tool that installs hosts over the LAN. It does not come with vmtool. |
| the tools    | netboot, dhcptool and unboundtool, which vmtool runs for a VM on the LAN. |
| fixed address | The address that `dhcpd.conf` gives to a MAC address.           |
| installer    | The OpenBSD install program: on the ISO image, or netboot's `bsd.rd`. |
| private key  | The secret half of an SSH key: the file of the public key, without `.pub`. |

## Retired words

Matched without regard to case, in the README, the manual, the script's
output and the completions.

| Retired           | Use          | Why                                   |
|-------------------|--------------|---------------------------------------|
| `virtual machine` | VM           | A second term for a VM.               |
| `directory`       | folder       | A second word for a folder.           |
| `guest`           | VM           | A second term for a VM.               |
| `disk image`      | disk         | A second term for the VM's disk.      |

## Checks

`tests/test_docs.sh`, which `make test` runs, checks that:

- the README's and the manual's sentences have at most 25 words, the README's
  steps are one sentence of at most 20 words, and the manual has at most 2000
  words of prose;
- the retired words stay out of the README, the manual, the script's strings
  and the completions;
- every option of the script is in the README's table;
- the files and links that the documents name exist;
- the README, the manual, the script and the completions use UK spelling;
- the CHANGELOG starts with the version of the script.
