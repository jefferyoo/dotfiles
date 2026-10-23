{ ... }:

{
  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Print dialog / queue viewer; its autostarted applet prompts for
  # credentials when a job is held for authentication.
  programs.system-config-printer.enable = true;

  # CMU campus printing (PaperCut). Release jobs at any campus printer by
  # tapping your CMU ID. Status: https://printing.andrew.cmu.edu
  # Setup reference: https://www.cmu.edu/computing/services/endpoint/printing-kiosks/how-to/print-linux.html
  hardware.printers.ensurePrinters = [
    {
      name = "CampusPrinting";
      description = "CMU Campus Printing";
      location = "Carnegie Mellon University";
      deviceUri = "https://printing.andrew.cmu.edu:9164/printers/CampusPrinting";
      model = "drv:///sample.drv/generic.ppd"; # Generic PostScript Printer
      ppdOptions = {
        # Andrew userID + password, prompted per job
        auth-info-required = "username,password";
        PageSize = "Letter";
      };
    }
  ];
}
